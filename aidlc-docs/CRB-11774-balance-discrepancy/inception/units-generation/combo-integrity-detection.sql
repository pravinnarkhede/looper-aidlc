/* ============================================================================
   CRB-11774 — Combo price integrity detection
   ----------------------------------------------------------------------------
   Purpose : List COMBO inventory items whose headline price does not equal the
             sum of their non-deleted component prices.
             Answers Adam Bailey's request on CRB-11774 for "a list of any other
             Combos created from the course that has the same issue".

   Target  : CC18 (Vista Valencia). Set @CourseID below, or leave NULL to scan
             every course on the instance.

   Safety  : READ-ONLY. SELECT statements only. No writes, no DDL, no temp
             objects. Safe to run against production.

   Note    : Uses SUM(Price) unweighted by Quantity, matching how the existing
             proration logic in EventProducts.cs / FoodOrder.cs computes the
             component total, and matching the ticket's own arithmetic
             (2.25 + 2.25 + 5.25 + 8.50 = 18.25).
   ============================================================================ */

DECLARE @CourseID BIGINT = NULL;   -- e.g. set to the CC18 course id; NULL = all courses


/* ---------------------------------------------------------------------------
   QUERY 1 — Mismatched combos (the answer to Adam's question)
   --------------------------------------------------------------------------- */

SELECT
    cfi.CourseID                                    AS CourseId,
    combo.ID                                        AS ComboItemDetailId,
    combo.Name                                      AS ComboName,
    combo.Price                                     AS ComboPrice,
    comp.ComponentSum                               AS ComponentSum,
    combo.Price - comp.ComponentSum                 AS Delta,
    comp.ComponentCount                             AS ComponentCount,
    CASE
        WHEN combo.Price < comp.ComponentSum THEN 'Combo priced BELOW components (discount)'
        WHEN combo.Price > comp.ComponentSum THEN 'Combo priced ABOVE components (uplift)'
    END                                             AS Direction
FROM        GF_CourseFoodItemDetail  AS combo
INNER JOIN  GF_CourseFoodItem        AS cfi
        ON  cfi.ID = combo.CourseFoodItemID
INNER JOIN  GF_InventoryCombo        AS ic
        ON  ic.CourseFoodItemDetailId = combo.ID
       AND  ic.IsDeleted = 0
CROSS APPLY (
    SELECT
        SUM(ISNULL(icd.Price, 0)) AS ComponentSum,
        COUNT(*)                  AS ComponentCount
    FROM   GF_InventoryComboDetail AS icd
    WHERE  icd.InventoryComboId = ic.Id
      AND  icd.IsDeleted = 0
) AS comp
WHERE   combo.InventoryType = 'COMBO'
  AND   ISNULL(combo.IsDeleted, 0) = 0
  AND   ISNULL(combo.IsActive, 1) = 1
  AND   comp.ComponentCount > 0
  AND   ISNULL(combo.Price, 0) <> comp.ComponentSum
  AND   (@CourseID IS NULL OR cfi.CourseID = @CourseID)
ORDER BY
    ABS(ISNULL(combo.Price, 0) - comp.ComponentSum) DESC,
    combo.Name;


/* ---------------------------------------------------------------------------
   QUERY 2 — Component breakdown for each mismatched combo
   Shows the individual component prices, so the operator can decide the
   correct pricing (which is what Adam is confirming with the course).
   --------------------------------------------------------------------------- */

SELECT
    cfi.CourseID            AS CourseId,
    combo.Name              AS ComboName,
    combo.Price             AS ComboPrice,
    component.Name          AS ComponentName,
    icd.Price               AS ComponentPrice,
    icd.UnitPrice           AS ComponentUnitPrice,
    icd.Quantity            AS ComponentQuantity
FROM        GF_CourseFoodItemDetail  AS combo
INNER JOIN  GF_CourseFoodItem        AS cfi
        ON  cfi.ID = combo.CourseFoodItemID
INNER JOIN  GF_InventoryCombo        AS ic
        ON  ic.CourseFoodItemDetailId = combo.ID
       AND  ic.IsDeleted = 0
INNER JOIN  GF_InventoryComboDetail  AS icd
        ON  icd.InventoryComboId = ic.Id
       AND  icd.IsDeleted = 0
LEFT JOIN   GF_CourseFoodItemDetail  AS component
        ON  component.ID = icd.CourseFoodItemDetailId
WHERE   combo.InventoryType = 'COMBO'
  AND   ISNULL(combo.IsDeleted, 0) = 0
  AND   ISNULL(combo.IsActive, 1) = 1
  AND   (@CourseID IS NULL OR cfi.CourseID = @CourseID)
  AND   EXISTS (
            SELECT 1
            FROM   GF_InventoryComboDetail AS x
            WHERE  x.InventoryComboId = ic.Id
              AND  x.IsDeleted = 0
            HAVING SUM(ISNULL(x.Price, 0)) <> ISNULL(combo.Price, 0)
        )
ORDER BY
    combo.Name,
    icd.Price;


/* ---------------------------------------------------------------------------
   QUERY 3 — Does Price ever differ from UnitPrice?
   ---------------------------------------------------------------------------
   NOT part of Adam's request. This settles design question D3 with evidence
   instead of assumption, and is the pre-merge check required by U2
   (see unit-of-work-dependency.md section 4).

   The event money paths currently use SUM(UnitPrice) as the proration
   denominator but prorate Price. If this query returns zero rows, the two
   columns always agree, the inconsistency is latent rather than active, and
   shipping U2 ahead of U3 is unambiguously safe.
   --------------------------------------------------------------------------- */

SELECT
    cfi.CourseID            AS CourseId,
    combo.Name              AS ComboName,
    component.Name          AS ComponentName,
    icd.Price               AS ComponentPrice,
    icd.UnitPrice           AS ComponentUnitPrice,
    icd.Price - icd.UnitPrice AS ColumnDelta
FROM        GF_InventoryComboDetail  AS icd
INNER JOIN  GF_InventoryCombo        AS ic
        ON  ic.Id = icd.InventoryComboId
       AND  ic.IsDeleted = 0
INNER JOIN  GF_CourseFoodItemDetail  AS combo
        ON  combo.ID = ic.CourseFoodItemDetailId
INNER JOIN  GF_CourseFoodItem        AS cfi
        ON  cfi.ID = combo.CourseFoodItemID
LEFT JOIN   GF_CourseFoodItemDetail  AS component
        ON  component.ID = icd.CourseFoodItemDetailId
WHERE   icd.IsDeleted = 0
  AND   ISNULL(icd.Price, -1) <> ISNULL(icd.UnitPrice, -1)
  AND   (@CourseID IS NULL OR cfi.CourseID = @CourseID)
ORDER BY
    ABS(ISNULL(icd.Price, 0) - ISNULL(icd.UnitPrice, 0)) DESC;
