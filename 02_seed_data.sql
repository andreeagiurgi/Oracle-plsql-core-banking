INSERT INTO exchange_rates (from_currency, to_currency, rate) VALUES ('EUR', 'RON', 4.9750);
INSERT INTO exchange_rates (from_currency, to_currency, rate) VALUES ('USD', 'RON', 4.6200);
INSERT INTO exchange_rates (from_currency, to_currency, rate) VALUES ('RON', 'EUR', 0.2010);
INSERT INTO exchange_rates (from_currency, to_currency, rate) VALUES ('RON', 'USD', 0.2165);
INSERT INTO exchange_rates (from_currency, to_currency, rate) VALUES ('EUR', 'USD', 1.0768);
INSERT INTO exchange_rates (from_currency, to_currency, rate) VALUES ('USD', 'EUR', 0.9286);

INSERT INTO clients (first_name, last_name, cnp, email) 
VALUES ('Andrei', 'Popescu', '1950512400123', 'andrei.popescu@email.ro');

INSERT INTO clients (first_name, last_name, cnp, email) 
VALUES ('Elena', 'Ionescu', '2980823400456', 'elena.ionescu@email.ro');

INSERT INTO clients (first_name, last_name, cnp, email) 
VALUES ('Mihai', 'Dumitrescu', '1900115400789', 'mihai.dumitrescu@email.ro');

INSERT INTO clients (first_name, last_name, cnp, email) 
VALUES ('Ioana', 'Radu', '2991104400321', 'ioana.radu@email.ro');

-- Andrei (client 1): are un cont curent în RON și unul în EUR
INSERT INTO accounts (client_id, iban, account_type, currency, balance, status) 
VALUES (1, 'RO49ABCD0000000000000001', 'CURRENT', 'RON', 5000.00, 'ACTIVE');

INSERT INTO accounts (client_id, iban, account_type, currency, balance, status) 
VALUES (1, 'RO49ABCD0000000000000002', 'CURRENT', 'EUR', 1200.00, 'ACTIVE');

-- Elena (client 2): are un cont curent în RON și un cont de economii (SAVINGS) cu dobândă 6% pe an (0.06)
INSERT INTO accounts (client_id, iban, account_type, currency, balance, interest_rate, status) 
VALUES (2, 'RO49ABCD0000000000000003', 'CURRENT', 'RON', 3200.50, 0, 'ACTIVE');

INSERT INTO accounts (client_id, iban, account_type, currency, balance, interest_rate, status) 
VALUES (2, 'RO49ABCD0000000000000004', 'SAVINGS', 'RON', 15000.00, 0.0600, 'ACTIVE');

-- Mihai (client 3): are un cont în USD și un cont BLOCAT (pentru teste de securitate)
INSERT INTO accounts (client_id, iban, account_type, currency, balance, status) 
VALUES (3, 'RO49ABCD0000000000000005', 'CURRENT', 'USD', 800.00, 'ACTIVE');

INSERT INTO accounts (client_id, iban, account_type, currency, balance, status) 
VALUES (3, 'RO49ABCD0000000000000006', 'CURRENT', 'RON', 450.00, 'BLOCKED');

-- Ioana (client 4): are un cont de economii în EUR cu dobândă 3.5% (0.035)
INSERT INTO accounts (client_id, iban, account_type, currency, balance, interest_rate, status) 
VALUES (4, 'RO49ABCD0000000000000007', 'SAVINGS', 'EUR', 4000.00, 0.0350, 'ACTIVE');

INSERT INTO transactions (source_account_id, destination_account_id, amount, currency, transaction_type, status, description)
VALUES (NULL, 1, 5500.00, 'RON', 'DEPOSIT', 'SUCCESS', 'Initial salary deposit');

INSERT INTO transactions (source_account_id, destination_account_id, amount, currency, transaction_type, status, description)
VALUES (1, 3, 500.00, 'RON', 'TRANSFER', 'SUCCESS', 'Dinner split transfer');

INSERT INTO transactions (source_account_id, destination_account_id, amount, currency, transaction_type, status, description)
VALUES (NULL, 4, 15000.00, 'RON', 'DEPOSIT', 'SUCCESS', 'Savings fund setup');
commit;
