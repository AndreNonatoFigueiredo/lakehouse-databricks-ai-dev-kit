CREATE OR REFRESH STREAMING TABLE ${catalogo}.${schema_silver}.unidades_consumidoras
-- ingerido_em chega sem fuso (TIMESTAMP_NTZ): o Delta exige habilitar o tipo
TBLPROPERTIES ('delta.feature.timestampNtz' = 'supported')
AS SELECT
  * EXCEPT (classe_consumo, bairro),
  -- sem isso o GROUP BY devolve 'residencial' e '  RESIDENCIAL ' como duas classes
  lower(trim(classe_consumo)) AS classe_consumo,
  -- bairro faltando e problema de cadastro: marca o fato, nao inventa bairro
  coalesce(bairro, 'nao informado') AS bairro
FROM STREAM(${catalogo}.${schema_bronze}.unidades_consumidoras)
WHERE id_uc IS NOT NULL
  AND id_conjunto IS NOT NULL;
