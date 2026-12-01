-- TechDistribuidora: consultas de negocio sobre la tabla "ordenes"
-- Columnas: fecha, id_orden, proveedor, descripcion, categoria, origen_categoria,
--           monto_usd, pais_origen, tipo_cambio, monto_ars, prioridad, alerta
-- Motor de prueba: SQLite (sintaxis estandar salvo strftime, que en SQL Server/Postgres cambia).

-- 1) Gasto por categoria, con participacion sobre el total
SELECT categoria,
       COUNT(*)                                         AS ordenes,
       ROUND(SUM(monto_usd), 2)                         AS gasto_usd,
       ROUND(100.0 * SUM(monto_usd) / SUM(SUM(monto_usd)) OVER (), 1) AS pct_del_total
FROM ordenes
GROUP BY categoria
ORDER BY gasto_usd DESC;

-- 2) Ranking de proveedores por gasto
SELECT RANK() OVER (ORDER BY SUM(monto_usd) DESC) AS posicion,
       proveedor,
       COUNT(*)                 AS ordenes,
       ROUND(SUM(monto_usd), 2) AS gasto_usd,
       ROUND(AVG(monto_usd), 2) AS ticket_promedio_usd
FROM ordenes
GROUP BY proveedor
ORDER BY posicion;

-- 3) Gasto mensual y variacion contra el mes anterior
WITH mensual AS (
  SELECT strftime('%Y-%m', fecha) AS mes,
         SUM(monto_usd)           AS gasto_usd
  FROM ordenes
  GROUP BY mes
)
SELECT mes,
       ROUND(gasto_usd, 2) AS gasto_usd,
       ROUND(100.0 * (gasto_usd - LAG(gasto_usd) OVER (ORDER BY mes))
             / LAG(gasto_usd) OVER (ORDER BY mes), 1) AS variacion_pct
FROM mensual
ORDER BY mes;

-- 4) Gasto acumulado dia a dia
SELECT fecha,
       ROUND(SUM(monto_usd), 2) AS gasto_dia_usd,
       ROUND(SUM(SUM(monto_usd)) OVER (ORDER BY fecha), 2) AS acumulado_usd
FROM ordenes
GROUP BY fecha
ORDER BY fecha;

-- 5) Ordenes con alerta (monto alto), de mayor a menor
SELECT id_orden, fecha, proveedor, categoria, monto_usd, monto_ars
FROM ordenes
WHERE alerta = 'SI'
ORDER BY monto_usd DESC;

-- 6) Distribucion por prioridad
SELECT prioridad,
       COUNT(*)                 AS ordenes,
       ROUND(SUM(monto_usd), 2) AS gasto_usd
FROM ordenes
GROUP BY prioridad
ORDER BY CASE prioridad WHEN 'alta' THEN 1 WHEN 'media' THEN 2 ELSE 3 END;

-- 7) Gasto por pais de origen: importado vs local
SELECT pais_origen,
       CASE WHEN pais_origen = 'Argentina' THEN 'local' ELSE 'importado' END AS tipo,
       COUNT(*)                 AS ordenes,
       ROUND(SUM(monto_usd), 2) AS gasto_usd
FROM ordenes
GROUP BY pais_origen
ORDER BY gasto_usd DESC;

-- 8) Cuanto clasifica cada metodo: reglas vs IA
SELECT origen_categoria,
       COUNT(*) AS ordenes,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM ordenes
GROUP BY origen_categoria;

-- 9) Categoria mas cara de cada proveedor (la de mayor gasto)
WITH x AS (
  SELECT proveedor, categoria, SUM(monto_usd) AS gasto_usd,
         ROW_NUMBER() OVER (PARTITION BY proveedor ORDER BY SUM(monto_usd) DESC) AS rn
  FROM ordenes
  GROUP BY proveedor, categoria
)
SELECT proveedor, categoria, ROUND(gasto_usd, 2) AS gasto_usd
FROM x
WHERE rn = 1
ORDER BY gasto_usd DESC;

-- 10) Evolucion mensual del tipo de cambio y efecto en el gasto en pesos
SELECT strftime('%Y-%m', fecha)  AS mes,
       ROUND(AVG(tipo_cambio), 2) AS tc_promedio,
       ROUND(SUM(monto_usd), 2)   AS gasto_usd,
       ROUND(SUM(monto_ars), 2)   AS gasto_ars
FROM ordenes
GROUP BY mes
ORDER BY mes;
