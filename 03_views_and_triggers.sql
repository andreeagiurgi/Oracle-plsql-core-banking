CREATE OR REPLACE VIEW vw_client_portfolio AS
SELECT 
    c.client_id,
    c.first_name || ' ' || c.last_name AS full_name,
    c.email,
    COUNT(a.account_id) AS total_accounts,
    ROUND(SUM(
        CASE 
            WHEN a.currency = 'RON' THEN a.balance
            ELSE a.balance * NVL(er.rate, 1)
        END
    ), 2) AS total_balance_ron
FROM clients c
LEFT JOIN accounts a ON c.client_id = a.client_id AND a.status = 'ACTIVE'
LEFT JOIN exchange_rates er ON a.currency = er.from_currency AND er.to_currency = 'RON'
GROUP BY c.client_id, c.first_name, c.last_name, c.email;




CREATE OR REPLACE VIEW vw_account_statements AS
WITH account_movements AS (
    SELECT 
        destination_account_id AS account_id,
        transaction_id,
        transaction_date,
        transaction_type,
        description,
        amount AS signed_amount
    FROM transactions
    WHERE status = 'SUCCESS' AND destination_account_id IS NOT NULL

    UNION ALL

    SELECT 
        source_account_id AS account_id,
        transaction_id,
        transaction_date,
        transaction_type,
        description,
        -amount AS signed_amount
    FROM transactions
    WHERE status = 'SUCCESS' AND source_account_id IS NOT NULL
)
SELECT 
    a.iban,
    c.first_name || ' ' || c.last_name AS client_name,
    m.transaction_id,
    m.transaction_date,
    m.transaction_type,
    m.description,
    m.signed_amount AS amount,
    a.currency,
    SUM(m.signed_amount) OVER (
        PARTITION BY m.account_id
        ORDER BY m.transaction_date, m.transaction_id
    ) AS running_balance
FROM account_movements m
JOIN accounts a ON m.account_id = a.account_id
JOIN clients c ON a.client_id = c.client_id;




CREATE OR REPLACE VIEW vw_client_transactions_summary AS
WITH client_ops AS (
    SELECT 
        a.client_id,
        t.transaction_id,
        'IN' AS direction,
        CASE
            WHEN t.currency='RON' THEN t.amount
            ELSE t.amount*NVL(er.rate, 1)
        END AS amount_ron
        FROM transactions t
        JOIN accounts a
        ON t.destination_account_id=a.account_id
        LEFT JOIN exchange_rates er
            ON t.currency=er.from_currency AND er.to_currency='RON'
        WHERE t.status='SUCCESS'
            AND t.destination_account_id IS NOT NULL
            
    UNION ALL

    SELECT 
        a.client_id,
        t.transaction_id,
        'OUT' AS direction,
        CASE
            WHEN t.currency='RON' THEN t.amount
            ELSE t.amount*NVL(er.rate, 1)
        END AS amount_ron
        FROM transactions t
        JOIN accounts a
        ON t.source_account_id=a.account_id
        LEFT JOIN exchange_rates er
            ON t.currency=er.from_currency AND er.to_currency='RON'
        WHERE t.status='SUCCESS'
            AND t.source_account_id IS NOT NULL)
            
SELECT c.client_id,
        c.first_name|| ' ' || c.last_name AS full_name,
        COUNT(DISTINCT cl.transaction_id) AS total_transactions,
         ROUND(SUM(CASE WHEN cl.direction='IN' THEN cl.amount_ron
                        ELSE 0
                  END),2) AS total_inflow_ron,
        ROUND(SUM(CASE WHEN cl.direction='OUT' THEN cl.amount_ron
                        ELSE 0
                    END), 2) AS total_outflow_ron, 
        ROUND(SUM(CASE WHEN cl.direction='IN' THEN cl.amount_ron
                        ELSE 0
                  END),2) -
        ROUND(SUM(CASE WHEN cl.direction='OUT' THEN cl.amount_ron
                        ELSE 0
        END), 2)  AS net_flow_ron,
        RANK() OVER (ORDER BY COUNT(DISTINCT cl.transaction_id) DESC) AS activity_rank
FROM clients c 
LEFT JOIN client_ops cl
    ON c.client_id=cl.client_id
GROUP BY c.client_id, c.first_name, c.last_name;
