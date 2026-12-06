-- 1
ALTER TABLE dbo.Abonentas
ADD nuolaida decimal(3,2) NOT NULL
    CONSTRAINT DF_Abonentas_nuolaida DEFAULT (0.00);
    
-- 2
ALTER TABLE dbo.Asmuo
ADD elPastas varchar(50) NULL;

-- 3
CREATE TABLE dbo.Domenas (
    domenoID int IDENTITY(1,1) PRIMARY KEY,
    pavadinimas varchar(15) NOT NULL
);

-- 4
INSERT INTO dbo.Domenas (pavadinimas)
VALUES
    ('gmail.com'),
    ('yahoo.com'),
    ('hotmail.com'),
    ('eif.viko.lt');

-- 5
WITH DomenuPasirinkimas AS (
    SELECT
        a.asmensID,
        d.pavadinimas,
        ROW_NUMBER() OVER (
            PARTITION BY a.asmensID
            ORDER BY NEWID()
        ) AS eile
    FROM dbo.Asmuo AS a
    CROSS JOIN dbo.Domenas AS d
)
UPDATE a
SET elPastas = LOWER(CONCAT(
    REPLACE(TRIM(a.vardas), ' ', ''), '.',
    REPLACE(TRIM(a.pavarde), ' ', ''), '@',
    d.pavadinimas
))
FROM dbo.Asmuo AS a
JOIN DomenuPasirinkimas AS d
    ON d.asmensID = a.asmensID
   AND d.eile = 1;

-- 6
CREATE TABLE dbo.Mob_telefonas (
    mobTelID int PRIMARY KEY,
    gamintojas varchar(15),
    modelis varchar(30),
    kaina float,
    [kaina/men] float
);

-- 7
ALTER TABLE dbo.Abonentas
ADD mobTelID int NULL;

-- 8
ALTER TABLE dbo.Abonentas
ADD CONSTRAINT FK_Abonentas_Mob_telefonas
    FOREIGN KEY (mobTelID)
    REFERENCES dbo.Mob_telefonas (mobTelID);

-- 9
CREATE TABLE #Telefonai (
    mobTelID int IDENTITY(1,1),
    gamintojas varchar(15),
    modelis varchar(30),
    kaina float,
    [kaina/men] float
);

BULK INSERT #Telefonai
FROM 'C:\Users\gabri\Downloads\mobilieji-telefonai.txt'
WITH (
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0a'
);

INSERT INTO dbo.Mob_telefonas (mobTelID, gamintojas, modelis, kaina, [kaina/men])
SELECT mobTelID, gamintojas, modelis, kaina, [kaina/men]
FROM #Telefonai;

DROP TABLE #Telefonai;

-- 10
WITH TelefonuPasirinkimas AS (
    SELECT
        a.abonentoID,
        t.mobTelID,
        ROW_NUMBER() OVER (
            PARTITION BY a.abonentoID
            ORDER BY NEWID()
        ) AS eile
    FROM dbo.Abonentas AS a
    CROSS JOIN dbo.Mob_telefonas AS t
    WHERE a.sutartiesPabaiga IS NULL
      AND a.mobTelID IS NULL
)
UPDATE a
SET mobTelID = t.mobTelID
FROM dbo.Abonentas AS a
JOIN TelefonuPasirinkimas AS t
    ON t.abonentoID = a.abonentoID
   AND t.eile = 1;

   
