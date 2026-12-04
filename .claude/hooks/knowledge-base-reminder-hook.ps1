# knowledge-base-reminder-hook.ps1
# Claude Code PostToolUse hook - deterministic backstop for CLAUDE.md's
# "MANDATORY: Knowledge Base" rule.
#
# That rule (invoke the knowledge-base-builder agent after every Inception
# stage approval and every Construction unit/Looper phase completion) is
# stated once in a long CLAUDE.md and relies on the model recalling it many
# turns later. This hook fires deterministically instead: when
# bridge-config.md or a feature's aidlc-state.md is edited (the two files
# CLAUDE.md already updates at exactly those checkpoints) AND the edit adds a
# completion marker, it feeds a reminder back into Claude's context via a
# PostToolUse block (exit code 2).
#
# BRIDGE PATCH (narrowed trigger): the original fired on EVERY edit to those two
# files (typo fixes, timestamps, template changes). It now fires only when the
# change increases the number of completion markers:  [x]  /  Complete  /  Testing  /  Approved.
#   - Edit:  compares old_string with new_string (what actually changed).
#   - Write: compares the new content with the version at git HEAD (empty if untracked).
# Lines that only list allowed values (containing " / " or a middle dot, or the status legends) are not
# counted, so creating a feature block from the bridge-config template does not fire.
# Edits that leave the marker count unchanged or lower (legend lines, wording, moving a unit back
# to In Progress) are silent. ASCII-only so it parses under Windows PowerShell 5.1.
#
# Silently exits (code 0) for any file that isn't one of those two triggers.

param()

try {
    $payload = [Console]::In.ReadToEnd() | ConvertFrom-Json
} catch { exit 0 }

$filePath = $payload.tool_input.file_path
if (-not $filePath) { exit 0 }

$isTrigger = ($filePath -match 'bridge-config\.md$') -or ($filePath -match 'aidlc-state\.md$')
if (-not $isTrigger) { exit 0 }

$markerPattern = '(?i)\[x\]|\bComplete\b|\bTesting\b|\bApproved\b'
function Get-MarkerCount([string]$text) {
    if (-not $text) { return 0 }
    $count = 0
    foreach ($line in ($text -split "`r?`n")) {
        # Skip lines that only LIST the allowed values (legends and "A / B / Complete" option lists):
        # they mention "Complete" without anything being complete.
        if ($line -match ' / ' -or $line -match [char]0x00B7 -or $line -match '(?i)status values|\*\*unit status\*\*') { continue }
        $count += ([regex]::Matches($line, $markerPattern)).Count
    }
    return $count
}

$newCount = 0
$oldCount = 0

if ($null -ne $payload.tool_input.new_string) {
    # Edit tool: compare exactly what changed.
    $newCount = Get-MarkerCount ([string]$payload.tool_input.new_string)
    $oldCount = Get-MarkerCount ([string]$payload.tool_input.old_string)
} elseif ($null -ne $payload.tool_input.content) {
    # Write tool: compare against the committed version, if any.
    $newCount = Get-MarkerCount ([string]$payload.tool_input.content)
    try {
        $dir  = Split-Path $filePath -Parent
        $name = Split-Path $filePath -Leaf
        $prev = & git -C $dir show ("HEAD:./" + $name) 2>$null
        if ($LASTEXITCODE -eq 0 -and $prev) { $oldCount = Get-MarkerCount ([string]($prev -join "`n")) }
    } catch { $oldCount = 0 }
} else {
    # Unknown payload shape: stay quiet rather than nag.
    exit 0
}

if ($newCount -le $oldCount) { exit 0 }

[Console]::Error.WriteLine(
    "Reminder (per CLAUDE.md 'MANDATORY: Knowledge Base'): '$filePath' was just updated and the edit " +
    "added a completion marker -- this is a knowledge-base-builder trigger point. Invoke the " +
    "knowledge-base-builder agent now for the Inception stage / Construction unit / Looper phase " +
    "that just completed, before moving on."
)
exit 2
