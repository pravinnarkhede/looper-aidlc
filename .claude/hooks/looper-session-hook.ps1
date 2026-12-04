# looper-session-hook.ps1
# Claude Code Stop hook - auto-logs ad-hoc session costs to the active RePIT's ## Sessions table.
# Silently exits when not in a looper task workspace or when looper-plan/implement already handled logging.
#
# BRIDGE PATCH (Windows PowerShell 5.1 compatibility) - differs from looper-code\hooks\looper-session-hook.ps1:
#   1. The null-coalescing operator (PowerShell 7+ only) is replaced by Get-Num.
#   2. The file is ASCII-only: the em dash in the AI Model column is built from [char]0x2014, because
#      PowerShell 5.1 reads a BOM-less UTF-8 file as ANSI and the em dash's last byte becomes a closing quote.
#   3. Transcripts are read as UTF-8.
#   4. The RePIT file is written as UTF-8 WITHOUT a BOM ([System.Text.Encoding]::UTF8 adds a BOM on 5.1).
#   5. Logic fix (not 5.1-specific): the ## Sessions zone no longer ends at the blank line before the table.
#   6. Logic fix (not 5.1-specific): the "already in Contributors" check uses (?m) so it can match mid-file.
#   7. Token usage is read from message.usage (where Claude Code writes it), counted once per message.id,
#      and the model falls back to the one recorded in the transcript when the payload carries none.
#   8. The "skip sessions that ran /looper-plan or /looper-implement" check matches the real transcript
#      shape of a slash-command user message, anchored so mere mentions of the command do not match.
#   9. One Sessions row per Claude Code session, updated in place on each Stop (tagged [<first 8 chars of session id>]).
#  10. Bridge layout: when cwd is the workspace root, the RePIT is found one level down, in the single
#      RePIT-* task folder whose name appears in the transcript (none or several -> no logging).
#      looper-code\VERSION is resolved from the task folder's parent instead of cwd's parent.
#  11. The text is given a trailing newline before the Contributors update, so a table at the end of
#      the file gets its row (the original silently skipped it).
#  12. Current per-model prices (Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.x, older 4.x) with 1-hour cache
#      writes at 2x; token counts and costs are formatted with the invariant culture, not the machine locale.
# Everything else is unchanged. If /looper-initialize overwrites this file, re-apply or re-copy from the bridge repo.

param()

# Null-safe integer: returns 0 when the value is missing (replaces the PS7 '??' operator).
function Get-Num($value) {
    if ($null -eq $value) { return 0 }
    return [int]$value
}

# --- 1. Parse hook payload from stdin ---
try {
    $payload = [Console]::In.ReadToEnd() | ConvertFrom-Json
} catch { exit 0 }

# Guard: prevent re-entrancy (Stop hook calling itself)
if ($payload.stop_hook_active -eq $true) { exit 0 }

$cwd            = $payload.cwd
$model          = $payload.model
$transcriptPath = $payload.transcript_path

if (-not $cwd) { exit 0 }

# --- 2. Detect looper context: find a RePIT file in cwd ---
$repitFiles = @(Get-ChildItem -Path $cwd -Filter "RePIT-*.md" -File -ErrorAction SilentlyContinue)
if ($repitFiles.Count -gt 0) {
    $repitPath = $repitFiles[0].FullName
} else {
    # BRIDGE PATCH 10: bridge sessions run from the workspace root, with each RePIT one level down
    # (RePIT-AIDLC-{feature}-E1\RePIT-AIDLC-{feature}-E1.md). Pick the task workspace this session
    # actually worked in: the one whose folder name appears in the transcript. Zero or several
    # matches -> exit, so a cost is never logged to the wrong RePIT.
    $candidates = @(Get-ChildItem -Path $cwd -Directory -Filter "RePIT-*" -ErrorAction SilentlyContinue | ForEach-Object {
        Get-ChildItem -Path $_.FullName -Filter "RePIT-*.md" -File -ErrorAction SilentlyContinue | Select-Object -First 1
    } | Where-Object { $_ })
    if ($candidates.Count -eq 0) { exit 0 }
    if (-not ($transcriptPath -and (Test-Path $transcriptPath))) { exit 0 }
    $transcriptText = Get-Content $transcriptPath -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    if (-not $transcriptText) { exit 0 }
    $matched = @($candidates | Where-Object { $transcriptText.Contains($_.Directory.Name) })
    if ($matched.Count -ne 1) { exit 0 }
    $repitPath = $matched[0].FullName
}
$taskDir = Split-Path $repitPath -Parent

# --- 3. Skip if this was a looper-plan or looper-implement session (they self-log) ---
if ($transcriptPath -and (Test-Path $transcriptPath)) {
    $transcriptRaw = Get-Content $transcriptPath -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    # Real transcripts record a slash command as a user message whose content starts with a
    # command-message tag (BRIDGE PATCH 8); the original only matched a "text":"/looper-plan" shape that
    # does not occur. The pattern is anchored on the JSON  "content":"  prefix so text that merely MENTIONS
    # the command (quote-escaped inside tool output or code) is not mistaken for an invocation.
    if ($transcriptRaw -match '"text"\s*:\s*"/looper-plan|"text"\s*:\s*"/looper-implement|"content"\s*:\s*"<command-message>looper-(plan|implement)</command-message>') { exit 0 }
}

# --- 4. Resolve author and agent version ---
$author = (& git -C $cwd config user.name 2>$null)
if (-not $author) { $author = $env:USERNAME }

$versionPath = Join-Path (Split-Path $taskDir -Parent) "looper-code\VERSION"
$agentVersion = if (Test-Path $versionPath) { (Get-Content $versionPath -Raw -ErrorAction SilentlyContinue).Trim() } else { "?" }
$agentLabel   = "looper-code v$agentVersion"

# --- 5. Read the transcript once: token usage and the model actually used (BRIDGE PATCH 7) ---
# Claude Code transcripts put usage at  message.usage  on "assistant" lines, not at the top level of a line.
# The same API message is written on several lines (one per content block) with identical usage, so
# usage is counted once per message.id - keeping the line with the highest output_tokens - to avoid
# multiplying every total by the number of content blocks. A flat top-level "usage" is still accepted.
[long]$inputTokens = 0; [long]$outputTokens = 0; [long]$cacheReadTokens = 0; [long]$cacheWriteTokens = 0; [long]$cacheWrite1hTokens = 0
$tokensFound     = $false
$transcriptModel = $null

if ($transcriptPath -and (Test-Path $transcriptPath)) {
    $byMessage = @{}
    $lineNo    = 0
    try {
        foreach ($ln in [System.IO.File]::ReadLines($transcriptPath)) {
            if ($ln.IndexOf('"usage"') -lt 0) { continue }
            try { $obj = $ln | ConvertFrom-Json } catch { continue }
            $usage = $obj.message.usage
            $msgId = $obj.message.id
            $msgModel = $obj.message.model
            if (-not $usage) { $usage = $obj.usage; $msgId = $null; $msgModel = $null }
            if (-not $usage) { continue }
            $lineNo++
            if (-not $msgId) { $msgId = "line-$lineNo" }
            $out = [long](Get-Num $usage.output_tokens)
            if ((-not $byMessage.ContainsKey($msgId)) -or $out -ge $byMessage[$msgId].Out) {
                $byMessage[$msgId] = @{ Out = $out; Usage = $usage }
            }
            if ($msgModel -and $msgModel -ne '<synthetic>') { $transcriptModel = $msgModel }
        }
    } catch {}
    foreach ($entry in $byMessage.Values) {
        $inputTokens      += Get-Num $entry.Usage.input_tokens
        $outputTokens     += Get-Num $entry.Usage.output_tokens
        $cacheReadTokens  += Get-Num $entry.Usage.cache_read_input_tokens
        $cw = Get-Num $entry.Usage.cache_creation_input_tokens
        $cacheWriteTokens += $cw
        # 1-hour cache writes are billed at 2x input (5-minute at 1.25x); use the TTL breakdown when present.
        $cw1h = 0
        if ($entry.Usage.cache_creation) { $cw1h = Get-Num $entry.Usage.cache_creation.ephemeral_1h_input_tokens }
        if ($cw1h -gt $cw) { $cw1h = $cw }
        $cacheWrite1hTokens += $cw1h
        $tokensFound = $true
    }
}

# --- 6. Derive AI model short name ---
# The Stop payload is not guaranteed to carry a model; fall back to the one seen in the transcript.
if (-not $model) { $model = $transcriptModel }
$modelShort = if ($model -match 'claude-(opus|sonnet|haiku|fable)-(\d+)-(\d+)') {
    "{0} {1}.{2}" -f (Get-Culture).TextInfo.ToTitleCase($Matches[1]), $Matches[2], $Matches[3]
} elseif ($model) { [string]$model } else { "unknown model" }
$emDash  = [string][char]0x2014
$aiModel = "Claude Code $emDash $modelShort"

# One row per Claude Code session (BRIDGE PATCH 9). A Stop event fires after every assistant turn and the
# transcript total is cumulative, so each event must UPDATE this session's row, not append another one.
$sessionId = $payload.session_id
if (-not $sessionId -and $transcriptPath) { $sessionId = [System.IO.Path]::GetFileNameWithoutExtension($transcriptPath) }
$sessionTag = $null
if ($sessionId) { $sessionTag = "[" + ([string]$sessionId).Substring(0, [Math]::Min(8, ([string]$sessionId).Length)) + "]" }
$commandLabel = if ($sessionTag) { "auto-logged $sessionTag" } else { "auto-logged" }

# --- 7. Format session values ---
$date = Get-Date -Format "yyyy-MM-dd"
$sessionCost = 0

if ($tokensFound) {
    # Anthropic first-party list prices, USD per million tokens (BRIDGE PATCH 12; source: Anthropic
    # pricing as of 2026-11 - re-check https://www.anthropic.com/pricing when models change).
    # Cache writes: 1.25x input for 5-minute TTL, 2x for 1-hour. Cache reads: per model (about 0.1x input,
    # lower on the newest models). Most specific pattern first. This is an estimate: it ignores fast mode,
    # batch discounts, Haiku 5.5's >100K-token tier and any plan/subscription billing.
    $priceTable = @(
        @{ Match = 'fable-5-2|mythos-5-2';      Input = 8;    Output = 40;   CacheRead = 0.20 },
        @{ Match = 'fable-5-1|mythos-5-1';      Input = 10;   Output = 50;   CacheRead = 0.25 },
        @{ Match = 'fable-5|mythos-5';          Input = 10;   Output = 50;   CacheRead = 1.00 },
        @{ Match = 'opus-5-5';                  Input = 4;    Output = 20;   CacheRead = 0.20 },
        @{ Match = 'opus-5|opus-4-[5-8]';       Input = 5;    Output = 25;   CacheRead = 0.50 },
        @{ Match = 'opus';                      Input = 15;   Output = 75;   CacheRead = 1.50 },
        @{ Match = 'sonnet-5-5';                Input = 2;    Output = 10;   CacheRead = 0.10 },
        @{ Match = 'sonnet-5';                  Input = 2;    Output = 10;   CacheRead = 0.20 },
        @{ Match = 'haiku-5-5';                 Input = 0.10; Output = 0.50; CacheRead = 0.01 },
        @{ Match = 'haiku-4-5';                 Input = 1;    Output = 5;    CacheRead = 0.10 },
        @{ Match = 'haiku';                     Input = 0.80; Output = 4;    CacheRead = 0.08 },
        @{ Match = '.';                         Input = 3;    Output = 15;   CacheRead = 0.30 }   # sonnet-4.x and unknown
    )
    $pricing = $null
    foreach ($p in $priceTable) { if ([string]$model -match $p.Match) { $pricing = $p; break } }
    if (-not $pricing) { $pricing = $priceTable[-1] }
    $cacheWrite5mTokens = $cacheWriteTokens - $cacheWrite1hTokens
    $sessionCost  = ($inputTokens / 1e6 * $pricing.Input) + ($outputTokens / 1e6 * $pricing.Output) +
                    ($cacheWrite5mTokens / 1e6 * $pricing.Input * 1.25) + ($cacheWrite1hTokens / 1e6 * $pricing.Input * 2) +
                    ($cacheReadTokens / 1e6 * $pricing.CacheRead)
    # Invariant culture (BRIDGE PATCH 12): the same digit grouping and decimal point on every machine,
    # so rows written by teammates in different locales stay comparable and the Total parser can read them.
    $inv   = [System.Globalization.CultureInfo]::InvariantCulture
    $iFmt  = "~" + $inputTokens.ToString("N0", $inv)
    $oFmt  = "~" + $outputTokens.ToString("N0", $inv)
    $crFmt = "~" + $cacheReadTokens.ToString("N0", $inv)
    $cwFmt = "~" + $cacheWriteTokens.ToString("N0", $inv)
    $cFmt  = "~$" + ([double]$sessionCost).ToString("F2", $inv)
} else {
    $iFmt = "~"; $oFmt = "~"; $crFmt = "~"; $cwFmt = "~"; $cFmt = "~$"
}

$newSessionRow = "| $date | $commandLabel | $aiModel | $iFmt | $oFmt | $crFmt | $cwFmt | $cFmt |"

# --- 8. Update ## Sessions table (line-by-line to stay robust against formatting variations) ---
$lines          = @(Get-Content $repitPath -Encoding UTF8)
$hasTotalRow    = (@($lines | Where-Object { $_ -match '\*\*Total\*\*' })).Count -gt 0
$outputLines    = [System.Collections.Generic.List[string]]::new()
$inSessions     = $false
$sawTable       = $false
$totalInserted  = $false
$runningCost    = $sessionCost

foreach ($line in $lines) {

    if ($line -match '^## Sessions\s*$') {
        $inSessions = $true
        $outputLines.Add($line)
        continue
    }

    if ($inSessions -and -not $totalInserted) {

        # Accumulate cost from existing data rows
        if ($line -match '^\| \d{4}-\d{2}-\d{2} \|') {
            # This session's earlier row is dropped here and re-added, updated, above the Total row.
            if ($hasTotalRow -and $sessionTag -and $line.Contains($sessionTag)) { continue }
            if ($line -match '~\$([\d.]+)\s*\|?\s*$') {
                $runningCost += [double]$Matches[1]
            }
            $outputLines.Add($line)
            continue
        }

        # Total row - insert new row above it, then emit updated Total
        if ($line -match '\*\*Total\*\*') {
            $outputLines.Add($newSessionRow)
            $totalFmt = "~$" + ([double]$runningCost).ToString("F2", [System.Globalization.CultureInfo]::InvariantCulture)
            $outputLines.Add("| | | | | | | **Total** | **$totalFmt** |")
            $totalInserted = $true
            continue  # discard the old Total row
        }

        # The template has a blank line between the "## Sessions" heading and the table, so a blank line
        # only ends the table zone once a table row has been seen (BRIDGE PATCH 5; the original ended the
        # zone at that first blank line and never logged a session). A blockquote always ends it.
        if ($line -match '^\|') { $sawTable = $true }
        if (($sawTable -and $line.Trim() -eq '') -or $line -match '^>') {
            $inSessions = $false
        }
    }

    $outputLines.Add($line)
}

# --- 9. Update ## Contributors table ---
$fileText       = $outputLines -join "`n"
# Get-Content drops the final newline; without it a Contributors table at the end of the file never
# matches the pattern below (or the new row lands above the last one). BRIDGE PATCH 11.
if (-not $fileText.EndsWith("`n")) { $fileText += "`n" }
$escapedAuthor  = [regex]::Escape($author)
$escapedAgent   = [regex]::Escape($agentLabel)
$escapedModel   = [regex]::Escape($aiModel)
$escapedDate    = [regex]::Escape($date)

$alreadyPresent = $fileText -match "(?m)^\| $escapedAuthor \| $escapedAgent \| $escapedModel \| $escapedDate \|"

if (-not $alreadyPresent) {
    $newContribRow = "| $author | $agentLabel | $aiModel | $date |"
    # Append after last data row inside ## Contributors table
    $fileText = $fileText -replace `
        '(?m)(## Contributors\r?\n\r?\n\| Author[^\n]*\n\|[-| ]+\n)((?:\|[^\n]*\n)*)', `
        "`$1`$2$newContribRow`n"
}

# --- 10. Write back (UTF-8, no BOM) ---
[System.IO.File]::WriteAllText($repitPath, $fileText, (New-Object System.Text.UTF8Encoding($false)))
