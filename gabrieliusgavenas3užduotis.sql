-- 1
SELECT
    p.papildomosPaslaugosPavadinimas,
    op.kaina
FROM dbo.Operatorius AS o
JOIN dbo.OperatoriausPapildomaPaslauga AS op
    ON op.operatoriausID = o.operatoriausID
JOIN dbo.PapildomaPaslauga AS p
    ON p.papildomosPaslaugosID = op.papildomosPaslaugosID
WHERE o.operatoriausPavadinimas = N'Tele2'
ORDER BY p.papildomosPaslaugosPavadinimas;

-- 2
SELECT
    o.operatoriausPavadinimas,
    p.papildomosPaslaugosPavadinimas,
    op.kaina
FROM dbo.OperatoriausPapildomaPaslauga AS op
JOIN dbo.Operatorius AS o
    ON o.operatoriausID = op.operatoriausID
JOIN dbo.PapildomaPaslauga AS p
    ON p.papildomosPaslaugosID = op.papildomosPaslaugosID
WHERE op.papildomosPaslaugosID IN (
    SELECT papildomosPaslaugosID
    FROM dbo.OperatoriausPapildomaPaslauga
    GROUP BY papildomosPaslaugosID
    HAVING COUNT(DISTINCT operatoriausID) = (
        SELECT COUNT(*) FROM dbo.Operatorius
    )
)
ORDER BY p.papildomosPaslaugosPavadinimas, o.operatoriausPavadinimas;

-- 3
SELECT
    z.zonosPavadinimas,
    COUNT(s.saliesKodas) AS valstybiuKiekis
FROM dbo.Zona AS z
LEFT JOIN dbo.Salis AS s
    ON s.zonosID = z.zonosID
GROUP BY z.zonosID, z.zonosPavadinimas
ORDER BY z.zonosID;

-- 4
SELECT TOP (1) WITH TIES
    o.operatoriausPavadinimas
FROM dbo.PaslaugosKainaZonoje AS k
JOIN dbo.Operatorius AS o
    ON o.operatoriausID = k.operatoriausID
JOIN dbo.Salis AS s
    ON s.zonosID = k.zonosID
JOIN dbo.Paslauga AS p
    ON p.paslaugosID = k.paslaugosID
WHERE s.saliesPavadinimas = N'Meksika'
  AND p.paslaugosPavadinimas = N'Skambučiai į užsienio tinklus, Eur/min.'
ORDER BY k.kaina DESC;

-- 5
SELECT TOP (1) WITH TIES
    o.operatoriausPavadinimas,
    ip.intPlanoPavadinimas,
    CAST(ip.kaina AS decimal(20, 10)) / ip.kiekisMB AS kainaUzMB
FROM dbo.InternetoPlanas AS ip
JOIN dbo.Operatorius AS o
    ON o.operatoriausID = ip.operatoriausID
WHERE ip.kiekisMB > 0
  AND ip.kaina IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.Planas AS p
      WHERE p.internetoPlanoID = ip.internetoPlanoID
  )
ORDER BY kainaUzMB ASC;

-- 6
WITH OperatoriuAbonentai AS (
    SELECT
        o.operatoriausPavadinimas,
        COUNT(a.abonentoID) AS abonentuKiekis
    FROM dbo.Operatorius AS o
    LEFT JOIN dbo.Planas AS p
        ON p.operatoriausID = o.operatoriausID
    LEFT JOIN dbo.Abonentas AS a
        ON a.planoID = p.planoID
    GROUP BY o.operatoriausID, o.operatoriausPavadinimas
)
SELECT
    operatoriausPavadinimas,
    abonentuKiekis,
    CAST(100.0 * abonentuKiekis / NULLIF(SUM(abonentuKiekis) OVER (), 0)
         AS decimal(5, 2)) AS dalisProcentais
FROM OperatoriuAbonentai
ORDER BY abonentuKiekis DESC;

-- 7
SELECT TOP (3) WITH TIES
    p.planoPavadinimas,
    COUNT(a.abonentoID) AS abonentuKiekis
FROM dbo.Planas AS p
LEFT JOIN dbo.Abonentas AS a
    ON a.planoID = p.planoID
GROUP BY p.planoID, p.planoPavadinimas
ORDER BY abonentuKiekis DESC;

-- 8
SELECT TOP (10)
    CONCAT(a.vardas, ' ', a.pavarde) AS pilnasVardas,
    m.miestoPavadinimas,
    ab.numeris,
    ab.sutartiesPradzia,
    ab.sutartiesPabaiga,
    o.operatoriausPavadinimas,
    p.planoPavadinimas,
    CASE WHEN EXISTS (
        SELECT 1
        FROM dbo.UzsakytasInternetoPlanas AS ip
        WHERE ip.abonentoID = ab.abonentoID
    ) THEN N'Taip' ELSE N'Ne' END AS uzsakytasPapildomasInternetas,
    CASE WHEN EXISTS (
        SELECT 1
        FROM dbo.UzsakytaPapildomaPaslauga AS pp
        WHERE pp.abonentoID = ab.abonentoID
    ) THEN N'Taip' ELSE N'Ne' END AS uzsakytosPapildomosPaslaugos
FROM dbo.Abonentas AS ab
JOIN dbo.Asmuo AS a
    ON a.asmensID = ab.asmensID
LEFT JOIN dbo.Miestas AS m
    ON m.miestoID = a.miestoID
JOIN dbo.Planas AS p
    ON p.planoID = ab.planoID
JOIN dbo.Operatorius AS o
    ON o.operatoriausID = p.operatoriausID
ORDER BY NEWID();

-- 9
SELECT TOP (5)
    r.abonentoID,
    COUNT(*) AS skambuciuKiekis
FROM dbo.RysysP2P AS r
JOIN dbo.Paslauga AS p
    ON p.paslaugosID = r.paslaugosID
WHERE p.paslaugosPavadinimas = N'Skambučiai į Lietuvos tinklus, Eur/min.'
  AND r.rysioInicializavimoVieta IS NULL
  AND r.rysioPradzia >= '20251001'
  AND r.rysioPradzia < '20251101'
GROUP BY r.abonentoID
ORDER BY skambuciuKiekis DESC, r.abonentoID;

-- 10
SELECT TOP (1) WITH TIES
    s.saliesPavadinimas,
    COUNT_BIG(*) AS skambuciuKiekis
FROM dbo.RysysP2P AS r
JOIN dbo.Salis AS s
    ON s.saliesKodas = r.adresatoSalis
JOIN dbo.Paslauga AS p
    ON p.paslaugosID = r.paslaugosID
WHERE p.paslaugosPavadinimas = N'Skambučiai į užsienio tinklus, Eur/min.'
GROUP BY s.saliesKodas, s.saliesPavadinimas
ORDER BY skambuciuKiekis DESC;