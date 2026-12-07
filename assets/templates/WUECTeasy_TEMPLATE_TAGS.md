# Tags du template WUECTeasy

Placez le fichier Word personnalisé sous : `assets/templates/WUECTeasy_template.docx`

Les tags doivent être écrits exactement avec la forme `{{TAG}}`.

## Données générales

- `{{PROJECT_NAME}}`
- `{{SYSTEM_NAME_1}}`
- `{{SYSTEM_POWER_1}}`
- `{{SYSTEM_HOUR_1}}`
- `{{SYSTEM_FLOW_RATE_1}}`
- `{{SYSTEM_NAME_2}}`
- `{{SYSTEM_POWER_2}}`
- `{{SYSTEM_HOUR_2}}`
- `{{SYSTEM_FLOW_RATE_2}}`
- `{{POWER_DIFFERENCE}}`
- `{{POWER_REDUCTION_PERCENT}}`
- `{{ANNUAL_CONSUMPTION_1}}`
- `{{ANNUAL_CONSUMPTION_2}}`
- `{{ANNUAL_SAVING_KWH}}`

## Puissance spécifique

- `{{SPECIFIC_POWER_1}}` — Puissance spécifique du système 1 en kWh/m³
- `{{SPECIFIC_POWER_2}}` — Puissance spécifique du système 2 en kWh/m³
- `{{SPECIFIC_POWER_DIFFERENCE}}` — Différence de puissance spécifique
- `{{SPECIFIC_POWER_REDUCTION_PERCENT}}` — Pourcentage de réduction de puissance spécifique

## Prix de l’électricité

- `{{ELECTRICITY_PRICE_1}}`
- `{{ELECTRICITY_PRICE_2}}`
- `{{ELECTRICITY_PRICE_3}}`

Pour chaque scénario 1, 2 ou 3 :

- `{{ANNUAL_COST_1_PRICE_1}}` — coût annuel du système 1 au scénario 1
- `{{ANNUAL_COST_2_PRICE_1}}` — coût annuel du système 2 au scénario 1
- `{{ANNUAL_SAVING_PRICE_1}}` — économie annuelle au scénario 1

Remplacez `1` en fin de tag par `2` ou `3` pour les autres prix.

## Coûts cumulés sur 1, 5 et 10 ans

Pour chaque scénario `PRICE_1`, `PRICE_2` ou `PRICE_3`, les durées disponibles sont `1Y`, `5Y` et `10Y` :

- `{{CUMULATIVE_COST_1_1Y_PRICE_1}}`
- `{{CUMULATIVE_COST_2_1Y_PRICE_1}}`
- `{{CUMULATIVE_SAVING_1Y_PRICE_1}}`
- `{{CUMULATIVE_COST_1_5Y_PRICE_1}}`
- `{{CUMULATIVE_COST_2_5Y_PRICE_1}}`
- `{{CUMULATIVE_SAVING_5Y_PRICE_1}}`
- `{{CUMULATIVE_COST_1_10Y_PRICE_1}}`
- `{{CUMULATIVE_COST_2_10Y_PRICE_1}}`
- `{{CUMULATIVE_SAVING_10Y_PRICE_1}}`

Exemple pour le scénario 3 sur 10 ans :

- `{{CUMULATIVE_COST_1_10Y_PRICE_3}}`
- `{{CUMULATIVE_COST_2_10Y_PRICE_3}}`
- `{{CUMULATIVE_SAVING_10Y_PRICE_3}}`
