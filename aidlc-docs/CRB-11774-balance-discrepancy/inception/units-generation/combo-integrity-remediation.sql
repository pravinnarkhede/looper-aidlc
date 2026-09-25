/* ============================================================================
   CRB-11774 — Combo price integrity REMEDIATION
   ----------------------------------------------------------------------------
   Scope   : COMBO MASTER DATA ONLY (Q-A = A).
             Repairs GF_InventoryComboDetail so component prices sum exactly to
             the combo's price.

             ⛔ This script does NOT touch GF_OrderDetails, GF_OrderLineItemTax,
                GF_EventProducts, or any posted financial record. Events already
                finalized against a mismatched combo are NOT corrected here.

   Mode    : PER-COMBO, HUMAN-REVIEWED (Q-B = C).
             Section 3 REPORTS the proposed new prices.
             Section 4 GENERATES one UPDATE statement per combo for a human to
             review and run individually. Nothing is written automatically.

   Method  : Reproduces the allocation rule already implemented in
             EventProducts.cs:1444-1458 and FoodOrder.cs:7564-7578 exactly —
             proportional by component Price, ordered ascending by Price, with
             the LAST component absorbing the rounding remainder so the new
             prices sum to the combo price with zero residual.

   Safety  : Sections 1-4 are READ-ONLY. Section 5 (the optional batch apply)
             is wrapped in an explicit transaction that ROLLS BACK by default —
             you must deliberately change @Commit to 1 to persist.
             Section 2 takes a backup of every row that could be touched.

   Target  : Set @CourseID. Leave NULL to scan all courses (report only —
             do NOT run a NULL-scoped apply).
   ============================================================================ */

SET NOCOUNT ON;

DECLARE @CourseID BIGINT = NULL;   -- e.g. the CC18 course id
DECLARE @Commit   BIT    = 0;      -- Section 5 only. 0 = rollback (default). 1 = persist.


/* ---------------------------------------------------------------------------
   SECTION 1 — Build the proposed changes
   ---------------------------------------------------------------------------
   Rounding note: T-SQL ROUND() on decimal rounds half away from zero, which
   matches MidpointRounding.AwayFromZero in the C# implementation.

   Tie-break note: the C# code uses OrderBy(o => o.Price), which is a stable
   sort preserving insertion order for equal prices. SQL has no inherent order,
   so Id is used as the tie-breaker. Where two components share the same Price
   this may pick a different "last" row than the application would — the
   TOTAL is identical either way, only which row absorbs the remainder differs.
   Section 3 flags any combo with tied prices so you can eyeball those.
   --------------------------------------------------------------------------- */

IF OBJECT_ID('tempdb..#Proposed') IS NOT NULL DROP TABLE #Proposed;

WITH combos AS (
    SELECT
        cfi.CourseID                        AS CourseId,
        combo.ID                            AS ComboItemDetailId,
        combo.Name                          AS ComboName,
        ISNULL(combo.Price, 0)              AS ComboPrice,
        ic.Id                               AS InventoryComboId
    FROM        GF_CourseFoodItemDetail AS combo
    INNER JOIN  GF_CourseFoodItem       AS cfi ON cfi.ID = combo.CourseFoodItemID
    INNER JOIN  GF_InventoryCombo       AS ic
            ON  ic.CourseFoodItemDetailId = combo.ID AND ic.IsDeleted = 0
    WHERE   combo.InventoryType = 'COMBO'
      AND   ISNULL(combo.IsDeleted, 0) = 0
      AND   ISNULL(combo.IsActive, 1) = 1
      AND   (@CourseID IS NULL OR cfi.CourseID = @CourseID)
),
comps AS (
    SELECT
        c.CourseId, c.ComboItemDetailId, c.ComboName, c.ComboPrice, c.InventoryComboId,
        icd.Id                              AS ComboDetailId,
        ISNULL(icd.Price, 0)                AS CurrentPrice,
        icd.UnitPrice                       AS CurrentUnitPrice,
        comp.Name                           AS ComponentName,
        ROW_NUMBER() OVER (PARTITION BY c.InventoryComboId
                           ORDER BY ISNULL(icd.Price, 0) ASC, icd.Id ASC) AS SeqAsc,
        COUNT(*)    OVER (PARTITION BY c.InventoryComboId)                AS CompCount,
        SUM(ISNULL(icd.Price, 0))
                    OVER (PARTITION BY c.InventoryComboId)                AS ComponentSum
    FROM        combos                  AS c
    INNER JOIN  GF_InventoryComboDetail AS icd
            ON  icd.InventoryComboId = c.InventoryComboId AND icd.IsDeleted = 0
    LEFT JOIN   GF_CourseFoodItemDetail AS comp ON comp.ID = icd.CourseFoodItemDetailId
),
mismatched AS (
    SELECT *,
           ComboPrice - ComponentSum AS Adjustable,
           /* factor = ROUND(adjustable * (100 / componentSum), 2) / 100  —  as in C# */
           CASE WHEN ComponentSum = 0 THEN 0
                ELSE ROUND(((ComboPrice - ComponentSum) * (100.0 / ComponentSum)), 2) / 100.0
           END AS Factor
    FROM   comps
    WHERE  ComboPrice <> ComponentSum
      AND  ComponentSum <> 0          -- cannot prorate against a zero base; reported separately in Section 3
),
adjusted AS (
    SELECT *,
           ROUND(CurrentPrice * Factor, 2) AS Adjust
    FROM   mismatched
),
running AS (
    SELECT *,
           /* sum of Adjust for all rows BEFORE this one, in ascending order */
           ISNULL(SUM(Adjust) OVER (PARTITION BY InventoryComboId
                                    ORDER BY SeqAsc
                                    ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0)
               AS AdjustBefore
    FROM   adjusted
)
SELECT
    CourseId, ComboItemDetailId, ComboName, ComboPrice, ComponentSum, Adjustable,
    ComboDetailId, ComponentName, CurrentPrice, CurrentUnitPrice, SeqAsc, CompCount,
    CAST(
        CASE WHEN SeqAsc = CompCount
             THEN CurrentPrice + (Adjustable - AdjustBefore)   -- last row absorbs the remainder
             ELSE CurrentPrice + Adjust
        END AS DECIMAL(18,2)
    ) AS NewPrice
INTO #Proposed
FROM running;


/* ---------------------------------------------------------------------------
   SECTION 2 — Backup every row that could be touched
   ---------------------------------------------------------------------------
   Run this BEFORE any apply. Keeps a timestamped copy so the change can be
   reversed row-by-row.
   --------------------------------------------------------------------------- */

DECLARE @BackupName SYSNAME =
    'GF_InventoryComboDetail_BKP_CRB11774_' + FORMAT(GETUTCDATE(), 'yyyyMMdd_HHmmss');

DECLARE @sql NVARCHAR(MAX) = N'
    SELECT icd.*, GETUTCDATE() AS BackedUpAtUtc
    INTO   dbo.' + QUOTENAME(@BackupName) + N'
    FROM   GF_InventoryComboDetail icd
    WHERE  icd.Id IN (SELECT ComboDetailId FROM #Proposed);';

EXEC sp_executesql @sql;
PRINT 'Backup table created: dbo.' + @BackupName;


/* ---------------------------------------------------------------------------
   SECTION 3 — DRY RUN REPORT (read-only)
   Review this before running anything in Section 4 or 5.
   --------------------------------------------------------------------------- */

-- 3a. Per-component: what would change
SELECT
    CourseId, ComboName, ComboPrice, ComponentSum, Adjustable,
    ComponentName, CurrentPrice, NewPrice,
    NewPrice - CurrentPrice AS Delta,
    CASE WHEN SeqAsc = CompCount THEN 'YES — absorbs remainder' ELSE '' END AS IsLastRow
FROM   #Proposed
ORDER BY ComboName, SeqAsc;

-- 3b. Per-combo reconciliation — EVERY row must show Reconciles = 'OK'
SELECT
    ComboName,
    ComboPrice,
    SUM(CurrentPrice)                       AS CurrentTotal,
    SUM(NewPrice)                           AS NewTotal,
    ComboPrice - SUM(NewPrice)              AS Residual,
    CASE WHEN SUM(NewPrice) = ComboPrice THEN 'OK' ELSE '*** MISMATCH — DO NOT APPLY ***' END AS Reconciles,
    CASE WHEN COUNT(DISTINCT CurrentPrice) < COUNT(*) THEN 'tied prices — verify last-row choice' ELSE '' END AS TieWarning
FROM   #Proposed
GROUP BY ComboItemDetailId, ComboName, ComboPrice
ORDER BY ComboName;

-- 3c. Combos this script CANNOT fix — handle manually
SELECT
    cfi.CourseID AS CourseId, combo.Name AS ComboName, combo.Price AS ComboPrice,
    'Component sum is zero or no non-deleted components — cannot prorate' AS Reason
FROM        GF_CourseFoodItemDetail AS combo
INNER JOIN  GF_CourseFoodItem       AS cfi ON cfi.ID = combo.CourseFoodItemID
INNER JOIN  GF_InventoryCombo       AS ic  ON ic.CourseFoodItemDetailId = combo.ID AND ic.IsDeleted = 0
CROSS APPLY (SELECT SUM(ISNULL(x.Price,0)) AS S, COUNT(*) AS C
             FROM GF_InventoryComboDetail x
             WHERE x.InventoryComboId = ic.Id AND x.IsDeleted = 0) AS agg
WHERE   combo.InventoryType = 'COMBO'
  AND   ISNULL(combo.IsDeleted, 0) = 0
  AND   ISNULL(combo.IsActive, 1) = 1
  AND   (agg.C = 0 OR agg.S = 0)
  AND   (@CourseID IS NULL OR cfi.CourseID = @CourseID);


/* ---------------------------------------------------------------------------
   SECTION 4 — GENERATE per-combo UPDATE statements  (Q-B = C)
   ---------------------------------------------------------------------------
   This is the intended path. It WRITES NOTHING. It emits one UPDATE per combo.
   Review each, confirm the pricing with the course, then run individually.

   Copy the GeneratedSql column out and execute the combos you have sign-off for.
   --------------------------------------------------------------------------- */

SELECT
    p.ComboName,
    p.ComboPrice,
    MAX(p.ComponentSum) AS ComponentSum,
    '-- ' + p.ComboName + ': ' + CAST(MAX(p.ComponentSum) AS VARCHAR(20))
        + ' -> ' + CAST(p.ComboPrice AS VARCHAR(20)) + CHAR(13) + CHAR(10)
    + 'UPDATE GF_InventoryComboDetail SET Price = v.NewPrice, UnitPrice = v.NewPrice, UpdatedAt = GETUTCDATE()'
        + CHAR(13) + CHAR(10)
    + 'FROM GF_InventoryComboDetail d JOIN (VALUES' + CHAR(13) + CHAR(10)
    + STUFF((
        SELECT ',' + CHAR(13) + CHAR(10) + '  (' + CAST(q.ComboDetailId AS VARCHAR(20)) + ','
               + CAST(q.NewPrice AS VARCHAR(20)) + ')'
        FROM   #Proposed q
        WHERE  q.ComboItemDetailId = p.ComboItemDetailId
        ORDER BY q.SeqAsc
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 3, '  (')
    + CHAR(13) + CHAR(10) + ') AS v(Id, NewPrice) ON v.Id = d.Id;'
        AS GeneratedSql
FROM   #Proposed p
GROUP BY p.ComboItemDetailId, p.ComboName, p.ComboPrice
ORDER BY p.ComboName;

/*  Note: UnitPrice is set alongside Price so the two columns stay in step —
    consistent with FoodBeverage.cs:1529-1530, which writes both from the same
    source value, and with the N-4 decision to treat Price as authoritative.  */


/* ---------------------------------------------------------------------------
   SECTION 5 — OPTIONAL batch apply  (rolls back unless you set @Commit = 1)
   ---------------------------------------------------------------------------
   ⛔ Only use this when the course has signed off on EVERY combo in the report.
      The per-combo path in Section 4 is the intended route for CRB-11774.
   ⛔ Do NOT run with @CourseID = NULL.
   --------------------------------------------------------------------------- */

IF @CourseID IS NULL
BEGIN
    PRINT 'Section 5 skipped: @CourseID is NULL. Scope to a single course before applying.';
END
ELSE IF EXISTS (SELECT 1 FROM #Proposed
                GROUP BY ComboItemDetailId, ComboPrice
                HAVING SUM(NewPrice) <> MAX(ComboPrice))
BEGIN
    PRINT 'Section 5 ABORTED: at least one combo does not reconcile. See report 3b.';
END
ELSE
BEGIN
    BEGIN TRAN;

        UPDATE d
        SET    d.Price     = p.NewPrice,
               d.UnitPrice = p.NewPrice,
               d.UpdatedAt = GETUTCDATE()
        FROM   GF_InventoryComboDetail d
        INNER JOIN #Proposed p ON p.ComboDetailId = d.Id;

        PRINT 'Rows updated: ' + CAST(@@ROWCOUNT AS VARCHAR(10));

        -- post-write verification
        SELECT c.Name AS ComboName, c.Price AS ComboPrice, SUM(icd.Price) AS NewComponentSum,
               CASE WHEN SUM(icd.Price) = c.Price THEN 'OK' ELSE '*** STILL MISMATCHED ***' END AS Verify
        FROM   GF_InventoryComboDetail icd
        INNER JOIN GF_InventoryCombo       ic ON ic.Id = icd.InventoryComboId
        INNER JOIN GF_CourseFoodItemDetail c  ON c.ID  = ic.CourseFoodItemDetailId
        WHERE  icd.Id IN (SELECT ComboDetailId FROM #Proposed) AND icd.IsDeleted = 0
        GROUP BY c.Name, c.Price;

    IF @Commit = 1
    BEGIN
        COMMIT TRAN;
        PRINT 'COMMITTED. Backup retained at dbo.' + @BackupName;
    END
    ELSE
    BEGIN
        ROLLBACK TRAN;
        PRINT 'ROLLED BACK (dry run). Set @Commit = 1 to persist.';
    END
END


/* ---------------------------------------------------------------------------
   ROLLBACK (if a committed apply needs reversing)
   ---------------------------------------------------------------------------
   Substitute the backup table name printed by Section 2:

     UPDATE d
     SET    d.Price = b.Price, d.UnitPrice = b.UnitPrice, d.UpdatedAt = GETUTCDATE()
     FROM   GF_InventoryComboDetail d
     INNER JOIN dbo.GF_InventoryComboDetail_BKP_CRB11774_<timestamp> b ON b.Id = d.Id;
   --------------------------------------------------------------------------- */
