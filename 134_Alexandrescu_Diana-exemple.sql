--CERINTA 12
--a)
SELECT 
    p.nume, p.prenume, i.data_internare,
    (  --aici incep subcererea sincronizata (3 tabele)
        SELECT c2.diagnostic
        FROM programare pr2
        JOIN consultatie c2 ON c2.cod_programare = pr2.cod_programare     
        JOIN internare i2 ON i2.cod_pacient = pr2.cod_pacient           
        WHERE pr2.cod_pacient = p.cod_pacient       -- p(interogarea ext) si p2(interogarea interna)
          AND (i2.data_externare - i2.data_internare) > 3  
        FETCH FIRST 1 ROW ONLY
    ) AS diagnostic
FROM pacient p   --fac asta pt fiecare pacient cu cond de internare de mai jos
JOIN internare i ON i.cod_pacient = p.cod_pacient
WHERE (i.data_externare - i.data_internare) > 5;

--b)
SELECT p.nume, p.prenume, t.durata, m.alergii
FROM (         -- tabel temporar ~ subcerere nesincronizata in FROM
    SELECT pr.cod_pacient, t1.durata
    FROM consultatie c
    JOIN tratament t1 ON c.cod_tratament = t1.cod_tratament     --legatura intre consultatie - tratament
    JOIN programare pr ON pr.cod_programare = c.cod_programare      --legatura consultatie de programare
    WHERE t1.durata >= (     --medie tratamente
          SELECT AVG(durata) 
          FROM tratament                           
    )
) t
JOIN pacient p ON p.cod_pacient = t.cod_pacient     --leg pacientul de rez obt din tabelul temporar
JOIN antecedent_medical am ON am.cod_pacient = p.cod_pacient
JOIN medicamente m ON m.cod_antecedent = am.cod_antecedent
WHERE (    --pacientul are alergii
     SELECT COUNT(*) 
     FROM medicamente m2
     JOIN antecedent_medical am2 ON am2.cod_antecedent = m2.cod_antecedent
     WHERE am2.cod_pacient = p.cod_pacient
)>=1;

--c)
SELECT p.nume, p.prenume, d.nume, d.prenume,
    COUNT(c.cod_consultatie) AS nr_consultatii,
    AVG(t.durata) AS durata_medie_tratamente
FROM pacient p
JOIN consultatie c ON c.cod_pacient = p.cod_pacient       --legatura pacient de consultatie
JOIN doctor d ON d.cod_doctor = c.cod_doctor          --legatura consultatie de doctor
JOIN tratament t ON t.cod_tratament = c.cod_tratament    -- legatura consultatie de tratament
GROUP BY p.cod_pacient, p.nume, p.prenume, d.cod_doctor, d.nume, d.prenume
HAVING COUNT(c.cod_consultatie)>=1      -- pacientul tb sa aiba cel putin o consultatie
   AND AVG(t.durata) >= (                    -- subcerere nesincronizata (medie tratamente)
        SELECT AVG(durata)
        FROM tratament                                          
   )
   AND d.cod_doctor IN (                        --subcerere nesincronizata (echipa doctor)
        SELECT pm.cod_doctor
        FROM personal_medical pm
        JOIN asistent_medical a ON a.cod_asistent = pm.cod_asistent
        WHERE a.nivel_studiu = 'Facultate'                      
   )
ORDER BY nr_consultatii DESC;

--d)
SELECT 
    d.nume, d.prenume,
    DECODE(d.grad,                          -- fac gradul sa fie mai usor de inteles
         'rezident', 'Incepator',
         'specialist', 'Mediu',
         'primar', 'Avansat'
) AS grad_tradus,
    NVL(COUNT(c.cod_consultatie), 0) AS nr_consultatii,   --in loc de NULL sa fie 0
    CASE 
        WHEN COUNT(c.cod_consultatie)>0 AND d.grad <> 'rezident' 
       	THEN MAX(c.diagnostic)         --afisez un diagnostic 
        ELSE NULL
    END AS diagnostic_prescris,
    CASE 
        WHEN COUNT(c.cod_consultatie)>0 AND d.grad <> 'rezident'
        	THEN ROUND(AVG(t.durata), 2)            -- medie durata tratamente prescrise
        ELSE NULL
    END AS durata_medie_tratamente
FROM doctor d
LEFT JOIN consultatie c ON d.cod_doctor = c.cod_doctor   --legatura doctor de consultatie
LEFT JOIN tratament t ON t.cod_tratament = c.cod_tratament
GROUP BY d.cod_doctor, d.nume, d.prenume, d.grad
ORDER BY nr_consultatii DESC;  

--e)
SELECT 
    UPPER(p.nume) AS nume,
    p.prenume AS prenume,
    LENGTH(p.nume) AS lungime_nume,
    SYSDATE AS data_verificarii,
    LAST_DAY(i.data_internare) AS posibile_prelungiri,
    (NVL(i.data_externare, SYSDATE)-i.data_internare) AS durata_zile,
    ROUND(MONTHS_BETWEEN(NVL(i.data_externare, SYSDATE), i.data_internare), 2) AS durata_luni,
    CASE 
        WHEN (NVL(i.data_externare, SYSDATE)-i.data_internare) <= 1 
            THEN 'Internare de scurta durata'
        WHEN (NVL(i.data_externare, SYSDATE)-i.data_internare) BETWEEN 2 AND 5 
            THEN 'Internare rezonabila'
        ELSE 'Internare de lunga durata'
    END AS tip_internare
FROM pacient p
JOIN internare i ON i.cod_pacient = p.cod_pacient
WHERE i.data_externare IS NOT NULL;   --exclud pacientii inca in spital

--f)
WITH consultatii_tratamente AS (    --leg consultatiile cu tratamentul (blocul de cerere)
    SELECT 
        d.cod_doctor,
        COUNT(c.cod_consultatie) AS nr_consultatii,
        NVL(SUM(t.durata), 0) AS durata_totala,
        NVL(AVG(t.durata), 0) AS durata_medie
    FROM doctor d
    LEFT JOIN consultatie c ON d.cod_doctor = c.cod_doctor   --leg doctor de consultatie
    LEFT JOIN tratament t ON t.cod_tratament = c.cod_tratament    --leg consultatie de tratament
    GROUP BY d.cod_doctor
)
SELECT 
    d.nume, d.prenume,
    DECODE(d.grad,                           -- traduc gradul doctorului
           'rezident',  'Incepator',
           'specialist','Mediu',
           'primar',    'Avansat',
           'Necunoscut') AS grad_tradus,
    NVL(cd.nr_consultatii, 0) AS nr_consultatii,
    NVL(cd.durata_totala, 0) AS durata_totala_tratamente,
    NVL(cd.durata_medie, 0)  AS durata_medie_tratamente
FROM doctor d
LEFT JOIN consultatii_tratamente cd ON d.cod_doctor = cd.cod_doctor
ORDER BY nr_consultatii DESC;


--CERINTA 13
--comanda UPDATE
--lista DOCTORI (inainte de modif)
SELECT d.cod_doctor, d.nume, d.prenume, d.grad, 
       COUNT(c.cod_consultatie) AS nr_consultatii
FROM doctor d
LEFT JOIN consultatie c ON d.cod_doctor = c.cod_doctor     
GROUP BY d.cod_doctor, d.nume, d.prenume, d.grad
ORDER BY nr_consultatii DESC;
--schimb gradul doctorilor rezidenti care au peste 2 consultatii in "specialist"
UPDATE doctor
SET grad = 'specialist'
WHERE grad = 'rezident'
  AND cod_doctor IN(
    SELECT c.cod_doctor
    FROM consultatie c
    GROUP BY c.cod_doctor
    HAVING COUNT(c.cod_consultatie) >= 2
  );
--lista DOCTORI (dupa modif)
SELECT d.cod_doctor, d.nume, d.prenume, d.grad, 
    	COUNT(c.cod_consultatie) AS nr_consultatii
FROM doctor d
LEFT JOIN consultatie c ON d.cod_doctor = c.cod_doctor
GROUP BY d.cod_doctor, d.nume, d.prenume, d.grad
ORDER BY nr_consultatii DESC;

--comanda INSERT
INSERT INTO pacient 
VALUES (seq_pacient.NEXTVAL, '6060101123456', 'Dicu', 'Ioana', TO_DATE('1995-08-19', 'YYYY-MM-DD'), 'F', '0700000001', 'A+', 1);

INSERT INTO pacient 
VALUES (seq_pacient.NEXTVAL, '6070201987654', 'Matrasescu', 'Stefan', TO_DATE('1992-12-01', 'YYYY-MM-DD'), 'M', '0700000002', 'O-', 2);

SELECT * from pacient

--comanda CREATE TABLE
CREATE TABLE pacienti_fara_consultatii AS
SELECT *
FROM pacient
WHERE cod_pacient NOT IN(
    SELECT p.cod_pacient
    FROM programare p      --din programare aflu daca nu are consultatii
    JOIN consultatie c ON p.cod_programare = c.cod_programare
);
SELECT * from pacienti_fara_consultatii

--comanda DELETE
DELETE FROM pacient
WHERE cod_pacient IN (
    SELECT cod_pacient 
    FROM pacienti_fara_consultatii
);

SELECT * FROM pacient
WHERE cod_pacient IN (
    SELECT cod_pacient 
    FROM pacienti_fara_consultatii
);


--CERINTA 14
CREATE OR REPLACE VIEW info_pacienti_consultatii AS
SELECT 
    UPPER(p.nume) AS nume_pacient, 
    INITCAP(p.prenume) AS prenume_pacient,               
    NVL(c.diagnostic, 'fara diagnostic') AS diagnostic,          
    TO_CHAR(c.data_consultatie, 'DD-MON-YYYY') AS data_consultatie,  
    d.nume AS nume_doctor,                   
    d.prenume AS prenume_doctor,                
    DECODE(d.grad,                                                
    	'rezident','Incepator',
       'specialist','Mediu',
       'primar','Avansat',
       'Necunoscut') AS grad_tradus,
    t.durata AS durata_tratament,              
    CASE         -- in fct de durata tratamentului
        WHEN t.durata < 5 
THEN 'tratament scurt'
        WHEN t.durata BETWEEN 5 AND 14 
THEN 'tratament mediu'
        ELSE 'tratament lung'
    END AS tip_tratament
FROM pacient p
JOIN programare pr ON pr.cod_pacient = p.cod_pacient                
JOIN consultatie c ON c.cod_programare = pr.cod_programare          
JOIN doctor d ON d.cod_doctor = c.cod_doctor                   
JOIN tratament t ON t.cod_tratament = c.cod_tratament;            

SELECT * FROM info_pacienti_consultatii;
