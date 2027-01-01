-- =====================================================================
-- GreenHarvest Agritech | Insight Bridge Analytics | Engagement IBA-2026-021
-- SQL deliverable. Database: greenharvest_agritech (tables: farms, harvests, deliveries)
-- Written for MySQL 8 (the script you were given is a MySQL import).
-- Every query was also executed against a SQLite copy of the same data to
-- check the results; result files are in /02_SQL/results.
-- NOTE: harvests.YieldKg, IrrigationMM and PricePerKg are stored as TEXT
-- (they contain 'unknown' / 'N/A'), so they are converted with CASE first.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 0. CLEANING VIEWS
-- ---------------------------------------------------------------------
-- Step 0a: base view = distinct rows (removes the 13 exact duplicates),
--          text standardised, placeholders -> NULL, zone taken from farms.
DROP VIEW IF EXISTS v_harvest_base;
CREATE VIEW v_harvest_base AS
SELECT DISTINCT
    h.HarvestID,
    h.FarmID,
    f.Zone,
    f.FarmName,
    f.SizeHectares                                   AS FarmSizeHa,
    f.IrrigationType,
    UPPER(TRIM(h.Crop))                              AS Crop,
    h.PlotAreaHectares                               AS PlotAreaHa,
    CASE WHEN h.YieldKg IS NULL OR TRIM(h.YieldKg) IN ('','unknown','n/a','N/A')
         THEN NULL ELSE CAST(h.YieldKg AS DECIMAL(14,2)) END       AS YieldKg,
    h.SpoilageKg,
    CASE WHEN h.IrrigationMM IS NULL OR TRIM(h.IrrigationMM) IN ('','unknown','n/a','N/A')
         THEN NULL ELSE CAST(h.IrrigationMM AS DECIMAL(10,2)) END  AS IrrigationMM,
    h.FertiliserKg,
    h.RainfallMM,
    h.TransportHoursToMarket                         AS TransportHours,
    CASE WHEN UPPER(TRIM(h.ColdChainUsed)) IN ('YES','Y') THEN 'Yes'
         WHEN UPPER(TRIM(h.ColdChainUsed)) IN ('NO','N')  THEN 'No'
         ELSE 'Unknown' END                          AS ColdChain,
    CASE WHEN h.PricePerKg IS NULL OR TRIM(h.PricePerKg) IN ('','unknown','n/a','N/A')
         THEN NULL ELSE CAST(h.PricePerKg AS DECIMAL(10,2)) END    AS PricePerKg
FROM harvests h
JOIN farms f ON f.FarmID = h.FarmID;

-- Step 0b: crop benchmark = average yield per ha of each crop (rows with yield > 0)
DROP VIEW IF EXISTS v_crop_benchmark;
CREATE VIEW v_crop_benchmark AS
SELECT Crop, AVG(YieldKg / PlotAreaHa) AS AvgYieldPerHa
FROM v_harvest_base
WHERE YieldKg > 0
GROUP BY Crop;

-- Step 0c: clean view = base + validity flags (rules R17-R22 in the cleaning log)
--   yield_valid    : yield > 0 and yield/ha not above 3 x crop average (unit-error rule)
--   spoilage_valid : yield valid, spoilage <= yield, and spoilage rate <= 50%
--   id_reused      : HarvestID appears on more than one different harvest
DROP VIEW IF EXISTS v_harvest_clean;
CREATE VIEW v_harvest_clean AS
SELECT b.*,
       b.YieldKg / b.PlotAreaHa                                         AS YieldPerHa,
       CASE WHEN b.YieldKg > 0 AND (b.YieldKg / b.PlotAreaHa) <= 3 * k.AvgYieldPerHa
            THEN 1 ELSE 0 END                                           AS yield_valid,
       CASE WHEN b.YieldKg > 0 AND (b.YieldKg / b.PlotAreaHa) <= 3 * k.AvgYieldPerHa
                 AND b.SpoilageKg <= b.YieldKg AND b.SpoilageKg / b.YieldKg <= 0.5
            THEN 1 ELSE 0 END                                           AS spoilage_valid,
       CASE WHEN (SELECT COUNT(*) FROM v_harvest_base x WHERE x.HarvestID = b.HarvestID) > 1
            THEN 1 ELSE 0 END                                           AS id_reused
FROM v_harvest_base b
LEFT JOIN v_crop_benchmark k ON k.Crop = b.Crop;

-- ---------------------------------------------------------------------
-- 1. SANITY CHECKS ON THE RAW TABLES
-- ---------------------------------------------------------------------
SELECT 'harvests rows (raw)'                 AS check_name, COUNT(*) AS n FROM harvests
UNION ALL SELECT 'harvests rows (after removing exact duplicates)', COUNT(*) FROM v_harvest_base
UNION ALL SELECT 'HarvestIDs reused on different harvests (distinct IDs)',
       COUNT(DISTINCT HarvestID) FROM v_harvest_clean WHERE id_reused = 1
UNION ALL SELECT 'harvests passing yield rules (yield_valid)', SUM(yield_valid) FROM v_harvest_clean
UNION ALL SELECT 'harvests passing spoilage rules (spoilage_valid)', SUM(spoilage_valid) FROM v_harvest_clean
UNION ALL SELECT 'deliveries rows', COUNT(*) FROM deliveries
UNION ALL SELECT 'deliveries with HarvestID not found in harvests',
       COUNT(*) FROM deliveries d WHERE NOT EXISTS (SELECT 1 FROM harvests h WHERE h.HarvestID = d.HarvestID)
UNION ALL SELECT 'deliveries rows sharing a HarvestID with another delivery',
       COUNT(*) FROM deliveries d WHERE (SELECT COUNT(*) FROM deliveries d2 WHERE d2.HarvestID = d.HarvestID) > 1;

-- ---------------------------------------------------------------------
-- 2. YIELD PER HECTARE BY CROP AND ZONE  (Business question 1)
--    Weighted = total kg / total hectares (not the average of ratios)
-- ---------------------------------------------------------------------
SELECT Crop, Zone,
       COUNT(*)                                   AS harvests,
       ROUND(SUM(YieldKg) / SUM(PlotAreaHa), 0)   AS yield_kg_per_ha
FROM v_harvest_clean
WHERE yield_valid = 1
GROUP BY Crop, Zone
ORDER BY Crop, Zone;

-- Best vs worst farm per crop (farms with at least 3 valid harvests of that crop)
WITH farm_crop AS (
    SELECT Crop, FarmID, COUNT(*) AS harvests, SUM(YieldKg) / SUM(PlotAreaHa) AS yph
    FROM v_harvest_clean WHERE yield_valid = 1
    GROUP BY Crop, FarmID HAVING COUNT(*) >= 3
)
SELECT Crop,
       COUNT(*)                         AS farms_compared,
       ROUND(MAX(yph), 0)               AS best_farm_kg_per_ha,
       ROUND(MIN(yph), 0)               AS worst_farm_kg_per_ha,
       ROUND(MAX(yph) / MIN(yph), 2)    AS best_to_worst_ratio
FROM farm_crop
GROUP BY Crop
ORDER BY Crop;

-- ---------------------------------------------------------------------
-- 3. REQUIRED JOIN: STORAGE DAYS + TRANSPORT MODE vs SPOILAGE
--    (Business question 3)
--    deliveries is joined to the cleaned harvests on HarvestID.
--    Only HarvestIDs that identify ONE harvest are used (id_reused = 0), because
--    deliveries has no FarmID, so a reused ID cannot be matched to the right harvest.
--    Delivery rows whose HarvestID appears twice in deliveries are also left out
--    (otherwise one harvest would be counted twice).
--    Spoilage rate is weighted: sum(spoilage kg) / sum(yield kg).
-- ---------------------------------------------------------------------
-- 3a. by transport mode and storage days
SELECT UPPER(TRIM(d.VehicleType))                       AS transport_mode,
       d.StorageDays                                    AS storage_days,
       COUNT(*)                                         AS deliveries,
       ROUND(SUM(h.SpoilageKg), 0)                      AS spoilage_kg,
       ROUND(100 * SUM(h.SpoilageKg) / SUM(h.YieldKg), 2) AS spoilage_pct
FROM deliveries d
JOIN v_harvest_clean h ON h.HarvestID = d.HarvestID
WHERE h.spoilage_valid = 1
  AND h.id_reused = 0
  AND (SELECT COUNT(*) FROM deliveries d2 WHERE d2.HarvestID = d.HarvestID) = 1
  AND d.StorageDays IS NOT NULL
GROUP BY UPPER(TRIM(d.VehicleType)), d.StorageDays
ORDER BY transport_mode, d.StorageDays;

-- 3b. storage days only
SELECT d.StorageDays AS storage_days, COUNT(*) AS deliveries,
       ROUND(100 * SUM(h.SpoilageKg) / SUM(h.YieldKg), 2) AS spoilage_pct
FROM deliveries d JOIN v_harvest_clean h ON h.HarvestID = d.HarvestID
WHERE h.spoilage_valid = 1 AND h.id_reused = 0 AND d.StorageDays IS NOT NULL
  AND (SELECT COUNT(*) FROM deliveries d2 WHERE d2.HarvestID = d.HarvestID) = 1
GROUP BY d.StorageDays ORDER BY d.StorageDays;

-- 3c. transport mode only
SELECT UPPER(TRIM(d.VehicleType)) AS transport_mode, COUNT(*) AS deliveries,
       ROUND(100 * SUM(h.SpoilageKg) / SUM(h.YieldKg), 2) AS spoilage_pct
FROM deliveries d JOIN v_harvest_clean h ON h.HarvestID = d.HarvestID
WHERE h.spoilage_valid = 1 AND h.id_reused = 0
  AND (SELECT COUNT(*) FROM deliveries d2 WHERE d2.HarvestID = d.HarvestID) = 1
GROUP BY UPPER(TRIM(d.VehicleType)) ORDER BY transport_mode;

-- ---------------------------------------------------------------------
-- 4. SPOILAGE vs TRANSPORT HOURS and COLD CHAIN (harvests table only)
-- ---------------------------------------------------------------------
SELECT TransportHours, ColdChain, COUNT(*) AS harvests,
       ROUND(100 * SUM(SpoilageKg) / SUM(YieldKg), 2) AS spoilage_pct
FROM v_harvest_clean
WHERE spoilage_valid = 1 AND TransportHours IS NOT NULL
GROUP BY TransportHours, ColdChain
ORDER BY TransportHours, ColdChain;

-- ---------------------------------------------------------------------
-- 5. VALUE OF SPOILAGE BY CROP AND ZONE (Business question 4)
--    Loss value = spoilage kg x price per kg, only where a price was recorded.
-- ---------------------------------------------------------------------
SELECT Crop, Zone,
       COUNT(*)                                      AS harvests_with_price,
       ROUND(SUM(SpoilageKg), 0)                     AS spoilage_kg,
       ROUND(SUM(SpoilageKg * PricePerKg), 0)        AS loss_value,
       ROUND(SUM(CASE WHEN ColdChain <> 'Yes' THEN SpoilageKg * PricePerKg ELSE 0 END), 0)
                                                     AS loss_value_without_cold_chain
FROM v_harvest_clean
WHERE spoilage_valid = 1 AND PricePerKg IS NOT NULL
GROUP BY Crop, Zone
ORDER BY loss_value DESC;

-- ---------------------------------------------------------------------
-- 6. REQUIRED QUERY: FARMS WHOSE DATA QUALITY IS TOO POOR TO INCLUDE
--    (Business question 5)
--    A record has an "impossible value" if ANY of these is true:
--      - yield is negative or zero                       (-450 placeholder / no data)
--      - yield per ha > 3 x crop average                 (suspected unit error)
--      - spoilage > yield, or spoilage rate > 50%        (impossible / implausible)
--      - plot area is larger than the whole farm         (cannot both be right)
--    Rule: exclude a farm when 25% or more of its records have an impossible value.
--    Why 25%: the farm rates are 0%-10% for 24 farms, then 29%, 65%, 75%, 82%.
--    There is a clear gap, so any cut-off between 11% and 28% gives the same list.
-- ---------------------------------------------------------------------
WITH flagged AS (
    SELECT b.FarmID, b.FarmName, b.Zone,
           CASE WHEN b.YieldKg <= 0
                  OR (b.YieldKg > 0 AND b.YieldKg / b.PlotAreaHa > 3 * k.AvgYieldPerHa)
                  OR (b.YieldKg > 0 AND (b.SpoilageKg > b.YieldKg OR b.SpoilageKg / b.YieldKg > 0.5))
                  OR b.PlotAreaHa > b.FarmSizeHa
                THEN 1 ELSE 0 END AS impossible,
           CASE WHEN b.PlotAreaHa > b.FarmSizeHa THEN 1 ELSE 0 END AS plot_gt_farm
    FROM v_harvest_base b
    LEFT JOIN v_crop_benchmark k ON k.Crop = b.Crop
)
SELECT FarmID, FarmName, Zone,
       COUNT(*)                                   AS records,
       SUM(impossible)                            AS records_with_impossible_values,
       ROUND(100.0 * SUM(impossible) / COUNT(*), 1) AS pct_impossible,
       SUM(plot_gt_farm)                          AS plot_larger_than_farm,
       CASE WHEN SUM(impossible) >= 0.25 * COUNT(*) THEN 'EXCLUDE' ELSE 'KEEP' END AS decision
FROM flagged
GROUP BY FarmID, FarmName, Zone
ORDER BY pct_impossible DESC;

-- ---------------------------------------------------------------------
-- 7. DATA QUALITY BY ZONE (Business question 5)
-- ---------------------------------------------------------------------
SELECT Zone,
       COUNT(*)                                                           AS records,
       ROUND(100.0 * AVG(CASE WHEN YieldKg IS NULL THEN 1 ELSE 0 END), 1)       AS pct_missing_yield,
       ROUND(100.0 * AVG(CASE WHEN IrrigationMM IS NULL THEN 1 ELSE 0 END), 1)  AS pct_missing_irrigation,
       ROUND(100.0 * AVG(CASE WHEN FertiliserKg IS NULL THEN 1 ELSE 0 END), 1)  AS pct_missing_fertiliser,
       ROUND(100.0 * AVG(CASE WHEN TransportHours IS NULL THEN 1 ELSE 0 END), 1) AS pct_missing_transport,
       ROUND(100.0 * AVG(CASE WHEN ColdChain = 'Unknown' THEN 1 ELSE 0 END), 1) AS pct_missing_cold_chain,
       ROUND(100.0 * AVG(CASE WHEN PricePerKg IS NULL THEN 1 ELSE 0 END), 1)    AS pct_missing_price,
       ROUND(100.0 * AVG(CASE WHEN YieldKg <= 0 THEN 1 ELSE 0 END), 1)          AS pct_zero_or_negative_yield,
       ROUND(100.0 * AVG(CASE WHEN PlotAreaHa > FarmSizeHa THEN 1 ELSE 0 END), 1) AS pct_plot_larger_than_farm
FROM v_harvest_base
GROUP BY Zone
ORDER BY Zone;
