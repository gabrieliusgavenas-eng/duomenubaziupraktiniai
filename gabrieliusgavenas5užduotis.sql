-- 1
SELECT
    COUNT(*) AS asmenuKiekis,
    COUNT(CASE WHEN atitikmuo.domenoID IS NULL THEN 1 END) AS netinkamuKiekis
FROM dbo.Asmuo AS a
OUTER APPLY (
    SELECT TOP (1) d.domenoID
    FROM dbo.Domenas AS d
    WHERE a.elPastas COLLATE Latin1_General_100_BIN2 = LOWER(CONCAT(
        REPLACE(TRIM(a.vardas), ' ', ''), '.',
        REPLACE(TRIM(a.pavarde), ' ', ''), '@',
        d.pavadinimas
    )) COLLATE Latin1_General_100_BIN2
) AS atitikmuo;

-- 2
SELECT
    d.pavadinimas AS domenas,
    COUNT(a.asmensID) AS asmenuKiekis
FROM dbo.Domenas AS d
LEFT JOIN dbo.Asmuo AS a
    ON RIGHT(a.elPastas, LEN(d.pavadinimas) + 1) = CONCAT('@', d.pavadinimas)
GROUP BY d.pavadinimas
ORDER BY asmenuKiekis DESC, domenas;

-- 3
GO
CREATE OR ALTER VIEW dbo.AbonentuPokalbiuLaikas AS
SELECT
    a.abonentoID,
    COALESCE(
        SUM(DATEDIFF_BIG(SECOND, r.rysioPradzia, r.rysioPabaiga)),
        0
    ) AS bendrasPokalbiuLaikasSek
FROM dbo.Abonentas AS a
LEFT JOIN dbo.RysysP2P AS r
    ON r.abonentoID = a.abonentoID
   AND r.paslaugosID IN (1, 4, 6)
GROUP BY a.abonentoID;
GO

-- 4
GO
CREATE OR ALTER VIEW dbo.AsmenuIlgiausiPokalbiai AS
WITH PokalbiuEile AS (
    SELECT
        ab.asmensID,
        r.adresatoNumeris,
        DATEDIFF_BIG(SECOND, r.rysioPradzia, r.rysioPabaiga) AS trukmeSek,
        ROW_NUMBER() OVER (
            PARTITION BY ab.asmensID
            ORDER BY DATEDIFF_BIG(SECOND, r.rysioPradzia, r.rysioPabaiga) DESC,
                     r.rysioPradzia, r.adresatoNumeris
        ) AS eile
    FROM dbo.Abonentas AS ab
    JOIN dbo.RysysP2P AS r
        ON r.abonentoID = ab.abonentoID
    WHERE r.paslaugosID IN (1, 4, 6)
      AND r.rysioPabaiga IS NOT NULL
)
SELECT
    a.asmensID,
    a.vardas,
    a.pavarde,
    p.trukmeSek AS ilgiausioPokalbioTrukmeSek,
    p.adresatoNumeris
FROM dbo.Asmuo AS a
LEFT JOIN PokalbiuEile AS p
    ON p.asmensID = a.asmensID
   AND p.eile = 1;
GO

-- 5
GO
CREATE OR ALTER VIEW dbo.OperatoriuInternetoLyderiai AS
WITH AbonentuSrautas AS (
    SELECT
        abonentoID,
        SUM(kiekisMB) AS bendrasKiekisMB
    FROM dbo.RysysInternetu
    GROUP BY abonentoID
),
OperatoriuEile AS (
    SELECT
        o.operatoriausPavadinimas,
        a.abonentoID,
        s.bendrasKiekisMB,
        ROW_NUMBER() OVER (
            PARTITION BY o.operatoriausID
            ORDER BY s.bendrasKiekisMB DESC, a.abonentoID
        ) AS eile
    FROM AbonentuSrautas AS s
    JOIN dbo.Abonentas AS a
        ON a.abonentoID = s.abonentoID
    JOIN dbo.Planas AS p
        ON p.planoID = a.planoID
    JOIN dbo.Operatorius AS o
        ON o.operatoriausID = p.operatoriausID
)
SELECT operatoriausPavadinimas, abonentoID, bendrasKiekisMB
FROM OperatoriuEile
WHERE eile = 1;
GO

-- 6
GO
CREATE OR ALTER FUNCTION dbo.VietiniuSkambuciuSuma (
    @abonentoID int,
    @metai int,
    @menuo int
)
RETURNS decimal(19,2)
AS
BEGIN
    DECLARE @menPradzia date = DATEFROMPARTS(@metai, @menuo, 1);
    DECLARE @kitoMenPradzia date = DATEADD(MONTH, 1, @menPradzia);
    DECLARE @tarifas decimal(10,4);
    DECLARE @lengvatosMinutes int = 0;
    DECLARE @lengvatosTarifas decimal(10,4) = 0;
    DECLARE @minutes bigint;
    DECLARE @minutesSuLengvata bigint;

    SELECT
        @tarifas = pr.kaina,
        @lengvatosMinutes = COALESCE(l.kiekis, 0),
        @lengvatosTarifas = COALESCE(l.kaina, 0)
    FROM dbo.Abonentas AS a
    JOIN dbo.PlanoRinkinys AS pr
        ON pr.planoID = a.planoID
       AND pr.paslaugosID = 1
    LEFT JOIN dbo.Lengvata AS l
        ON l.rinkinioID = pr.rinkinioID
    WHERE a.abonentoID = @abonentoID;

    SELECT @minutes = COALESCE(SUM(
        CAST(CEILING(DATEDIFF_BIG(SECOND, r.rysioPradzia, r.rysioPabaiga) / 60.0) AS bigint)
    ), 0)
    FROM dbo.RysysP2P AS r
    WHERE r.abonentoID = @abonentoID
      AND r.paslaugosID = 1
      AND r.rysioInicializavimoVieta IS NULL
      AND r.rysioPradzia >= @menPradzia
      AND r.rysioPradzia < @kitoMenPradzia
      AND r.rysioPabaiga > r.rysioPradzia;

    SET @minutesSuLengvata = CASE
        WHEN @minutes < @lengvatosMinutes THEN @minutes
        ELSE @lengvatosMinutes
    END;

    RETURN @minutesSuLengvata * @lengvatosTarifas
         + (@minutes - @minutesSuLengvata) * @tarifas;
END;
GO

-- 7
GO
CREATE OR ALTER FUNCTION dbo.AbipusiaiBendraveAbonentai (
    @metai int,
    @menuo int
)
RETURNS TABLE
AS
RETURN (
    WITH MenesioKontaktai AS (
        SELECT DISTINCT
            r.abonentoID AS siuntejoID,
            a.abonentoID AS gavejoID
        FROM dbo.RysysP2P AS r
        JOIN dbo.Abonentas AS a
            ON a.numeris = r.adresatoNumeris
        WHERE r.paslaugosID IN (1, 2, 4, 5, 6)
          AND r.rysioPradzia >= DATEFROMPARTS(@metai, @menuo, 1)
          AND r.rysioPradzia < DATEADD(MONTH, 1, DATEFROMPARTS(@metai, @menuo, 1))
    )
    SELECT
        pirmyn.siuntejoID AS abonentas1ID,
        pirmyn.gavejoID AS abonentas2ID
    FROM MenesioKontaktai AS pirmyn
    JOIN MenesioKontaktai AS atgal
        ON atgal.siuntejoID = pirmyn.gavejoID
       AND atgal.gavejoID = pirmyn.siuntejoID
    WHERE pirmyn.siuntejoID < pirmyn.gavejoID
);
GO

GO

-- 8
CREATE OR ALTER PROCEDURE dbo.PrateskAbonentoSutarti
    @abonentoID int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @pradzia date;
    DECLARE @senaPabaiga date;
    DECLARE @naujaPabaiga date;
    DECLARE @trukmeMenesiais int;
    DECLARE @pratesimoDienos int;

    BEGIN TRANSACTION;

    SELECT
        @pradzia = sutartiesPradzia,
        @senaPabaiga = sutartiesPabaiga
    FROM dbo.Abonentas WITH (UPDLOCK)
    WHERE abonentoID = @abonentoID;

    IF @pradzia IS NULL OR @senaPabaiga IS NULL OR @senaPabaiga <= @pradzia
        THROW 50001, N'Abonentas turi turėti galiojančias terminuotos sutarties datas.', 1;

    SET @trukmeMenesiais = DATEDIFF(MONTH, @pradzia, @senaPabaiga);

    SET @naujaPabaiga = CASE
        WHEN DATEADD(MONTH, @trukmeMenesiais, @pradzia) = @senaPabaiga
            THEN DATEADD(MONTH, @trukmeMenesiais, @senaPabaiga)
        ELSE DATEADD(DAY, DATEDIFF(DAY, @pradzia, @senaPabaiga), @senaPabaiga)
    END;

    SET @pratesimoDienos = DATEDIFF(DAY, @senaPabaiga, @naujaPabaiga);

    UPDATE dbo.Abonentas
    SET sutartiesPabaiga = @naujaPabaiga
    WHERE abonentoID = @abonentoID;

    UPDATE dbo.UzsakytaPapildomaPaslauga
    SET atsisakymoData = DATEADD(DAY, @pratesimoDienos, atsisakymoData)
    WHERE abonentoID = @abonentoID
      AND CAST(atsisakymoData AS date) = @senaPabaiga;

    UPDATE dbo.UzsakytasInternetoPlanas
    SET atsisakymoData = DATEADD(DAY, @pratesimoDienos, atsisakymoData)
    WHERE abonentoID = @abonentoID
      AND CAST(atsisakymoData AS date) = @senaPabaiga;

    UPDATE dbo.UzsakytaLengvata
    SET atsisakymoData = DATEADD(DAY, @pratesimoDienos, atsisakymoData)
    WHERE abonentoID = @abonentoID
      AND CAST(atsisakymoData AS date) = @senaPabaiga;

    COMMIT TRANSACTION;

    SELECT
        @abonentoID AS abonentoID,
        @senaPabaiga AS ankstesnePabaiga,
        @naujaPabaiga AS naujaPabaiga;
END;
GO

-- 9
CREATE OR ALTER FUNCTION dbo.AbonentoMenesioSaskaita (
    @abonentoID int,
    @metai int,
    @menuo int
)
RETURNS @Saskaita TABLE (
    abonentoID int,
    menesioPradzia date,
    planoMokestis decimal(19,2),
    skambuciai decimal(19,2),
    sms decimal(19,2),
    mms decimal(19,2),
    vaizdoSkambuciai decimal(19,2),
    internetas decimal(19,2),
    papildomosPaslaugos decimal(19,2),
    uzsakytosLengvatos decimal(19,2),
    bendraSuma decimal(19,2),
    trukstaTarifu bit
)
AS
BEGIN
    IF @metai IS NULL OR @menuo IS NULL
       OR @metai NOT BETWEEN 1753 AND 9998 OR @menuo NOT BETWEEN 1 AND 12
        RETURN;

    DECLARE @menPradzia date = DATEFROMPARTS(@metai, @menuo, 1);
    DECLARE @menPabaiga date = DATEADD(MONTH, 1, @menPradzia);
    DECLARE @dienos int = DATEDIFF(DAY, @menPradzia, @menPabaiga);
    DECLARE @nuo date;
    DECLARE @iki date;
    DECLARE @planoID int;
    DECLARE @operatoriausID int;
    DECLARE @internetoPlanoID int;
    DECLARE @planoKaina decimal(19,2);
    DECLARE @nuolaida decimal(3,2);

    SELECT
        @nuo = GREATEST(@menPradzia, a.sutartiesPradzia),
        @iki = LEAST(@menPabaiga, COALESCE(a.sutartiesPabaiga, @menPabaiga)),
        @planoID = p.planoID,
        @operatoriausID = p.operatoriausID,
        @internetoPlanoID = p.internetoPlanoID,
        @planoKaina = p.kaina,
        @nuolaida = a.nuolaida
    FROM dbo.Abonentas AS a
    JOIN dbo.Planas AS p ON p.planoID = a.planoID
    WHERE a.abonentoID = @abonentoID;

    IF @planoID IS NULL OR @nuo >= @iki
        RETURN;

    DECLARE @planoMokestis decimal(19,2) =
        @planoKaina * (1 - @nuolaida) * DATEDIFF(DAY, @nuo, @iki) / @dienos;
    DECLARE @skambuciai decimal(19,2);
    DECLARE @sms decimal(19,2);
    DECLARE @mms decimal(19,2);
    DECLARE @vaizdoSkambuciai decimal(19,2);
    DECLARE @internetas decimal(19,2);
    DECLARE @papildomosPaslaugos decimal(19,2);
    DECLARE @uzsakytosLengvatos decimal(19,2);
    DECLARE @trukstaRysioTarifo int;
    DECLARE @trukstaInternetoTarifo bit = 0;

    DECLARE @LengvatuPaketai TABLE (
        rinkinioID int,
        kiekis decimal(19,6),
        mokestis decimal(19,6)
    );

    INSERT INTO @LengvatuPaketai (rinkinioID, kiekis, mokestis)
    SELECT l.rinkinioID,
           SUM(l.kiekis * dalis.menesioDalis),
           SUM(l.kaina * dalis.menesioDalis)
    FROM dbo.UzsakytaLengvata AS u
    JOIN dbo.UzsakomaLengvata AS l ON l.komplektoID = u.komplektoID
    JOIN dbo.PlanoRinkinys AS p ON p.rinkinioID = l.rinkinioID
    CROSS APPLY (VALUES (
        DATEDIFF(DAY, GREATEST(@nuo, CAST(u.uzsakymoData AS date)),
                     LEAST(@iki, COALESCE(CAST(u.atsisakymoData AS date), @iki)))
        * 1.0 / @dienos
    )) AS dalis(menesioDalis)
    WHERE u.abonentoID = @abonentoID
      AND p.planoID = @planoID
      AND dalis.menesioDalis > 0
    GROUP BY l.rinkinioID;

    SELECT @uzsakytosLengvatos = COALESCE(SUM(mokestis), 0)
    FROM @LengvatuPaketai;

    WITH RysioKiekiai AS (
        SELECT
            r.paslaugosID,
            CASE WHEN r.paslaugosID = 4 THEN s.zonosID END AS adresatoZona,
            SUM(CASE
                WHEN r.paslaugosID IN (1, 4, 6)
                    THEN CEILING(DATEDIFF_BIG(SECOND, r.rysioPradzia, r.rysioPabaiga) / 60.0)
                ELSE 1
            END) AS kiekis
        FROM dbo.RysysP2P AS r
        LEFT JOIN dbo.Salis AS s ON s.saliesKodas = r.adresatoSalis
        WHERE r.abonentoID = @abonentoID
          AND r.rysioPradzia >= @nuo AND r.rysioPradzia < @iki
        GROUP BY r.paslaugosID, CASE WHEN r.paslaugosID = 4 THEN s.zonosID END
    ),
    RysioKainos AS (
        SELECT
            r.paslaugosID,
            LEAST(r.kiekis, COALESCE(l.kiekis, 0)) * COALESCE(l.kaina, 0)
            + kiekiai.virsytasKiekis * COALESCE(pr.kaina, z.kaina, 0) AS suma,
            CASE WHEN kiekiai.virsytasKiekis > 0
                      AND COALESCE(pr.kaina, z.kaina) IS NULL THEN 1 ELSE 0 END AS trukstaTarifo
        FROM RysioKiekiai AS r
        LEFT JOIN dbo.PlanoRinkinys AS pr
            ON pr.planoID = @planoID AND pr.paslaugosID = r.paslaugosID
        LEFT JOIN dbo.Lengvata AS l ON l.rinkinioID = pr.rinkinioID
        LEFT JOIN @LengvatuPaketai AS pak ON pak.rinkinioID = pr.rinkinioID
        LEFT JOIN dbo.PaslaugosKainaZonoje AS z
            ON z.operatoriausID = @operatoriausID
           AND z.paslaugosID = r.paslaugosID AND z.zonosID = r.adresatoZona
        CROSS APPLY (VALUES (
            GREATEST(0, r.kiekis - COALESCE(l.kiekis, 0) - FLOOR(COALESCE(pak.kiekis, 0)))
        )) AS kiekiai(virsytasKiekis)
    )
    SELECT
        @skambuciai = COALESCE(SUM(CASE WHEN paslaugosID IN (1, 4) THEN suma END), 0),
        @sms = COALESCE(SUM(CASE WHEN paslaugosID IN (2, 5) THEN suma END), 0),
        @mms = COALESCE(SUM(CASE WHEN paslaugosID = 3 THEN suma END), 0),
        @vaizdoSkambuciai = COALESCE(SUM(CASE WHEN paslaugosID = 6 THEN suma END), 0),
        @trukstaRysioTarifo = COALESCE(MAX(trukstaTarifo), 0)
    FROM RysioKainos;

    SELECT @papildomosPaslaugos = COALESCE(SUM(p.kaina * dalis.galiojimoDienos / @dienos), 0)
    FROM dbo.UzsakytaPapildomaPaslauga AS u
    JOIN dbo.OperatoriausPapildomaPaslauga AS p
        ON p.oprPapildomosPslgsID = u.oprPapildomosPslgsID
    CROSS APPLY (VALUES (
        DATEDIFF(DAY, GREATEST(@nuo, CAST(u.uzsakymoData AS date)),
                     LEAST(@iki, COALESCE(CAST(u.atsisakymoData AS date), @iki)))
    )) AS dalis(galiojimoDienos)
    WHERE u.abonentoID = @abonentoID
      AND dalis.galiojimoDienos > 0;

    DECLARE @duomenysMB decimal(19,2);
    DECLARE @itrauktaMB decimal(19,6) = 0;
    DECLARE @papildomaMB decimal(19,6);
    DECLARE @internetoPaketoMokestis decimal(19,6);
    DECLARE @virsytaMB decimal(19,2);
    DECLARE @tarifasMB decimal(10,4);

    SELECT @duomenysMB = COALESCE(SUM(kiekisMB), 0)
    FROM dbo.RysysInternetu
    WHERE abonentoID = @abonentoID
      AND rysioPradzia >= @nuo AND rysioPradzia < @iki;

    SELECT @itrauktaMB = kiekisMB, @tarifasMB = papildomaKaina
    FROM dbo.InternetoPlanas
    WHERE internetoPlanoID = @internetoPlanoID;

    SELECT
        @papildomaMB = COALESCE(SUM(p.kiekisMB * dalis.menesioDalis), 0),
        @internetoPaketoMokestis = COALESCE(SUM(p.kaina * dalis.menesioDalis), 0),
        @tarifasMB = COALESCE(MAX(p.papildomaKaina), @tarifasMB)
    FROM dbo.UzsakytasInternetoPlanas AS u
    JOIN dbo.InternetoPlanas AS p ON p.internetoPlanoID = u.internetoPlanoID
    CROSS APPLY (VALUES (
        DATEDIFF(DAY, GREATEST(@nuo, CAST(u.uzsakymoData AS date)),
                     LEAST(@iki, COALESCE(CAST(u.atsisakymoData AS date), @iki)))
        * 1.0 / @dienos
    )) AS dalis(menesioDalis)
    WHERE u.abonentoID = @abonentoID
      AND dalis.menesioDalis > 0;

    SET @virsytaMB = GREATEST(0, @duomenysMB - @itrauktaMB - @papildomaMB);
    SET @internetas = @internetoPaketoMokestis + @virsytaMB * COALESCE(@tarifasMB, 0);
    IF @virsytaMB > 0 AND @tarifasMB IS NULL
        SET @trukstaInternetoTarifo = 1;

    INSERT INTO @Saskaita
    SELECT
        @abonentoID, @menPradzia, @planoMokestis,
        @skambuciai, @sms, @mms, @vaizdoSkambuciai, @internetas,
        @papildomosPaslaugos, @uzsakytosLengvatos,
        CASE WHEN @trukstaRysioTarifo = 0 AND @trukstaInternetoTarifo = 0
             THEN @planoMokestis + @skambuciai + @sms + @mms + @vaizdoSkambuciai
                + @internetas + @papildomosPaslaugos + @uzsakytosLengvatos
        END,
        GREATEST(@trukstaRysioTarifo, @trukstaInternetoTarifo);

    RETURN;
END;
GO
