-- 1
SELECT COUNT(*) AS IrasuKiekis
FROM dbo.Miestas;

-- 2
SELECT
    p.planoPavadinimas,
    p.kaina AS planoKaina,
    ip.intPlanoPavadinimas,
    ip.kiekisMB,
    ip.kaina AS internetoPlanoKaina,
    o.operatoriausPavadinimas
FROM dbo.Planas AS p
INNER JOIN dbo.InternetoPlanas AS ip
    ON p.internetoPlanoID = ip.internetoPlanoID
INNER JOIN dbo.Operatorius AS o
    ON p.operatoriausID = o.operatoriausID;
    
    -- 3
SELECT DISTINCT
    o.operatoriausPavadinimas,
    p.planoPavadinimas,
    p.kaina AS planoKaina
FROM dbo.Operatorius AS o
JOIN dbo.Planas AS p
    ON p.operatoriausID = o.operatoriausID
JOIN dbo.PlanoRinkinys AS r
    ON r.planoID = p.planoID
JOIN dbo.Paslauga AS s
    ON s.paslaugosID = r.paslaugosID
JOIN dbo.Lengvata AS l
    ON l.rinkinioID = r.rinkinioID
WHERE s.paslaugosPavadinimas = N'Skambučiai į Lietuvos tinklus, Eur/min.'
  AND l.kiekis >= 100
  AND l.kaina = 0
ORDER BY o.operatoriausPavadinimas, p.planoPavadinimas;

-- 4
SELECT
    m.miestoPavadinimas,
    COUNT(a.asmensID) AS naudotojuKiekis
FROM dbo.Miestas AS m
LEFT JOIN dbo.Asmuo AS a
    ON a.miestoID = m.miestoID
GROUP BY m.miestoID, m.miestoPavadinimas
ORDER BY naudotojuKiekis DESC, m.miestoPavadinimas;

-- 5
SELECT m.miestoPavadinimas
FROM dbo.Miestas AS m
LEFT JOIN dbo.Asmuo AS a
    ON a.miestoID = m.miestoID
WHERE a.asmensID IS NULL;

-- 6
WITH MiestuSuvestine AS (
    SELECT
        m.miestoID,
        COUNT(a.asmensID) AS naudotojuKiekis
    FROM dbo.Miestas AS m
    LEFT JOIN dbo.Asmuo AS a
        ON a.miestoID = m.miestoID
    GROUP BY m.miestoID
)
SELECT
    AVG(NULLIF(1.0 * naudotojuKiekis, 0)) AS vidurkisBeTusciuMiestu,
    AVG(1.0 * naudotojuKiekis) AS vidurkisVisuoseMiestuose
FROM MiestuSuvestine;

-- 7
SELECT TOP (1) WITH TIES
    o.operatoriausPavadinimas,
    COUNT(p.planoID) AS planuKiekis
FROM dbo.Operatorius AS o
LEFT JOIN dbo.Planas AS p
    ON p.operatoriausID = o.operatoriausID
GROUP BY o.operatoriausID, o.operatoriausPavadinimas
ORDER BY planuKiekis DESC;

-- 8
SELECT
    a.vardas,
    a.pavarde,
    p.planoPavadinimas,
    ab.sutartiesPradzia
FROM dbo.Abonentas AS ab
JOIN dbo.Asmuo AS a
    ON a.asmensID = ab.asmensID
JOIN dbo.Planas AS p
    ON p.planoID = ab.planoID
WHERE ab.sutartiesPradzia >= '20250103'
  AND ab.sutartiesPradzia < '20250111'
ORDER BY ab.sutartiesPradzia, a.pavarde, a.vardas;

-- 9
SELECT
    o.operatoriausPavadinimas,
    AVG(p.kaina) AS vidutineKaina
FROM dbo.Operatorius AS o
LEFT JOIN dbo.Planas AS p
    ON p.operatoriausID = o.operatoriausID
GROUP BY o.operatoriausID, o.operatoriausPavadinimas
ORDER BY vidutineKaina DESC;

-- 10
SELECT
    o.operatoriausPavadinimas,
    COUNT(DISTINCT op.papildomosPaslaugosID) AS paslauguKiekis
FROM dbo.Operatorius AS o
LEFT JOIN dbo.OperatoriausPapildomaPaslauga AS op
    ON op.operatoriausID = o.operatoriausID
GROUP BY o.operatoriausID, o.operatoriausPavadinimas
ORDER BY paslauguKiekis DESC, o.operatoriausPavadinimas;