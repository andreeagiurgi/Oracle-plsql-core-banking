CREATE OR REPLACE PACKAGE pkg_client_management AS

    FUNCTION fn_generate_iban(
        p_account_id IN NUMBER ) RETURN VARCHAR2;

    PROCEDURE sp_register_client (
        p_first_name IN clients.first_name%TYPE,
        p_last_name IN clients.last_name%TYPE,
        p_email IN clients.email%TYPE,
        p_cnp IN clients.cnp%TYPE,
        p_client_id OUT clients.client_id%TYPE);
        
    PROCEDURE sp_open_account (
        p_client_id IN accounts.client_id%TYPE,
        p_currency IN accounts.currency%TYPE,
        p_account_type IN accounts.account_type%TYPE,
        p_initial_deposit IN NUMBER := 0,
        p_account_id OUT accounts.account_id%TYPE,
        p_iban OUT accounts.iban%TYPE);
    
END pkg_client_management;
/

CREATE OR REPLACE PACKAGE BODY pkg_client_management AS 
    
    FUNCTION fn_generate_iban (
        p_account_id IN NUMBER) RETURN VARCHAR2 AS
    BEGIN
      IF p_account_id IS NULL OR p_account_id <=0 THEN 
        RAISE_APPLICATION_ERROR(-20001, 'Invalid account ID for IBAN generation. ');
     END IF;
    RETURN 'RO49ABCD' || LPAD(TO_CHAR(p_account_id), 16, '0');
    END fn_generate_iban;
    
    PROCEDURE sp_register_client (
        p_first_name IN clients.first_name%TYPE,
        p_last_name IN clients.last_name%TYPE,
        p_email IN clients.email%TYPE,
        p_cnp IN clients.cnp%TYPE,
        p_client_id OUT clients.client_id%TYPE) AS
    BEGIN 
        IF p_cnp IS NULL OR LENGTH(TRIM(p_cnp)) <> 13 THEN
            RAISE_APPLICATION_ERROR(-20007, 'Invalid CNP: must be exactly 13 digits.');
        END IF;
        
        IF p_email IS NULL OR INSTR(p_email, '@')=0 OR INSTR(p_email, '.')=0 THEN
           RAISE_APPLICATION_ERROR(-20002, 'Invalid email format.');
        END IF;
        
        INSERT INTO clients (first_name, last_name, email, cnp)
        VALUES(TRIM(p_first_name), TRIM(p_last_name), LOWER(TRIM(p_email)), TRIM(p_cnp));
        SELECT client_id INTO p_client_id
        FROM clients
        WHERE email = LOWER(TRIM(p_email));
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(-20003, 'a client with this email already exists. ');
    END sp_register_client;
    
    PROCEDURE sp_open_account (
        p_client_id IN accounts.client_id%TYPE,
        p_currency IN accounts.currency%TYPE,
        p_account_type IN accounts.account_type%TYPE,
        p_initial_deposit IN NUMBER := 0,
        p_account_id OUT accounts.account_id%TYPE,
        p_iban OUT accounts.iban%TYPE
        ) AS
         v_client_exists NUMBER;
         v_currency_ok NUMBER;
         v_clean_curr VARCHAR(3) := UPPER(TRIM(p_currency));
         v_clean_type VARCHAR(20) := UPPER(TRIM(p_account_type));
    BEGIN
        IF p_initial_deposit < 0 THEN
         RAISE_APPLICATION_ERROR(-20004, 'Initial deposit cannot be negative. ');
        END IF;
        
        SELECT COUNT(*) INTO v_client_exists
        FROM clients
        WHERE client_id=p_client_id;
        
        IF v_client_exists = 0 THEN
         RAISE_APPLICATION_ERROR (-20005, 'client ID' || P_CLIENT_ID || 'does not exist. ');
        END IF;
        
        IF v_clean_curr <> 'RON' THEN
            SELECT COUNT(*) INTO v_currency_ok
            FROM exchange_rates
            WHERE UPPER(TRIM(from_currency)) = v_clean_curr;
            IF v_currency_ok=0 THEN
             RAISE_APPLICATION_ERROR(-20006, 'Unsupported currency: ' || v_clean_curr);
             END IF;
        END IF;
        
        INSERT INTO accounts (client_id, iban, currency, balance, account_type, status)
        VALUES (p_client_id, 'TEMP_' || SUBSTR(SYS_GUID(), 1, 19), v_clean_curr, p_initial_deposit, v_clean_type, 'ACTIVE')
        RETURNING account_id INTO p_account_id;
        
        p_iban := fn_generate_iban(p_account_id);
        
        UPDATE accounts
        SET iban=p_iban
        WHERE account_id=p_account_id;
        
        IF p_initial_deposit > 0 THEN
          INSERT INTO transactions (source_account_id, destination_account_id, amount, currency, transaction_type, status, description)
          VALUES (NULL, p_account_id, p_initial_deposit, v_clean_curr, 'DEPOSIT', 'SUCCESS', 'Initial account opening deposit');
        END IF;
    END sp_open_account;
END pkg_client_management;
/

---------------------------------------------------------------------------------------------------------------------------------------------

CREATE OR REPLACE PACKAGE pkg_banking_engine AS

    PROCEDURE sp_deposit(
        p_account_id IN accounts.account_id%TYPE,
        p_amount IN NUMBER,
        p_description IN transactions.description%TYPE:= 'Cash deposit',
        p_transaction_id OUT transactions.transaction_id%TYPE);
        
    PROCEDURE sp_withdraw (
        p_account_id IN accounts.account_id%TYPE,
        p_amount IN NUMBER,
        p_description IN transactions.description%TYPE:='Cash withdrawal',
        p_transaction_id OUT transactions.transaction_id%TYPE);
        
    PROCEDURE sp_transfer (
        p_from_account_id IN accounts.account_id%TYPE,
        p_to_account_id IN accounts.account_id%TYPE,
        p_amount IN NUMBER,
        p_description IN transactions.description%TYPE:='Bank transfer',
        p_transaction_id OUT transactions.transaction_id%TYPE);
        
END pkg_banking_engine;
/

CREATE OR REPLACE PACKAGE BODY pkg_banking_engine AS

    PROCEDURE sp_deposit(
        p_account_id IN accounts.account_id%TYPE,
        p_amount IN NUMBER,
        p_description IN transactions.description%TYPE:= 'Cash deposit',
        p_transaction_id OUT transactions.transaction_id%TYPE) AS
        v_status accounts.status%TYPE;
        v_currency accounts.currency%TYPE;
        BEGIN 
        IF p_amount<=0 OR p_amount IS NULL THEN
         RAISE_APPLICATION_ERROR(-20010, 'Deposit amount must be greater than zero. ');
        END IF;
        
        BEGIN 
            SELECT status, currency
            INTO v_status, v_currency
            FROM accounts
            WHERE account_id=p_account_id
            FOR update;
        EXCEPTION 
           WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20011, ' Account ID' || p_account_id || 'does not exist. ');
        END;
        
        IF UPPER(TRIM(v_status)) <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20012, 'Account is not active. ');
        END IF;
        
        UPDATE accounts
        SET balance=balance+p_amount
        WHERE account_id=p_account_id;
        
        INSERT INTO transactions(source_account_id, destination_account_id, amount, description, transaction_type, status, currency)
            VALUES (NULL, p_account_id, p_amount, p_description, 'DEPOSIT', 'SUCCESS', v_currency) 
        RETURNING transaction_id INTO p_transaction_id;
        
    END sp_deposit;
        
    PROCEDURE sp_withdraw(
        p_account_id IN accounts.account_id%TYPE,
        p_amount IN NUMBER,
        p_description IN transactions.description%TYPE:='Cash withdrawal',
        p_transaction_id OUT transactions.transaction_id%TYPE) AS 
        v_status accounts.status%TYPE;
        v_currency accounts.currency%TYPE;
        v_balance accounts.balance%TYPE;
        
        BEGIN
        
          IF p_amount IS NULL OR p_amount<=0 THEN 
            RAISE_APPLICATION_ERROR(-20014, 'Withdrawl must be geater than zero. ');
        END IF;
        
        BEGIN
          SELECT status, currency, balance
          INTO v_status, v_currency, v_balance
          FROM accounts
          WHERE account_id=p_account_id
          FOR UPDATE;
          
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20013, 'Account ID ' || p_account_id || 'does not exist. ');
        END;
        
        IF UPPER(TRIM(v_status)) <> 'ACTIVE' THEN
          RAISE_APPLICATION_ERROR(-20015, 'Account is not active.');
        END IF;
        
        IF v_balance<p_amount THEN 
        RAISE_APPLICATION_ERROR(-20016, 'Insufficient funds. ');
        END IF;
        
        UPDATE accounts
        SET balance=balance-p_amount
        WHERE p_account_id=account_id;
        
        INSERT INTO transactions(source_account_id, destination_account_id, amount, currency, transaction_type, status, description)
        VALUES (p_account_id, NULL, p_amount, v_currency, 'WITHDRAWAL', 'SUCCESS', p_descriptIon)
        RETURNING transaction_id INTO p_transaction_id;
        
    END sp_withdraw;
    
    PROCEDURE sp_transfer(
      p_from_account_id IN accounts.account_id%TYPE,
      p_to_account_id IN accounts.account_id%TYPE,
      p_amount IN NUMBER,
      p_description IN transactions.description%TYPE:='Bank transfer',
      p_transaction_id OUT transactions.transaction_id%TYPE) AS
      v_from_balance accounts.balance%TYPE;
      v_from_currency accounts.currency%TYPE;
      v_from_status accounts.status%TYPE;
      v_to_status accounts.status%TYPE;
      v_to_currency accounts.currency%TYPE;
      v_dummy_id accounts.account_id%TYPE;
      v_rate NUMBER := 1;
      v_converted_amount NUMBER;
      
      BEGIN
      
      IF p_amount<=0 OR p_amount IS NULL THEN
       RAISE_APPLICATION_ERROR(-20017, 'Amount must be greater than 0. ');
      END IF;
      
      IF p_from_account_id=p_to_account_id THEN
       RAISE_APPLICATION_ERROR(-20018, 'Cannot transfer to the same account. ');
      END IF;
      
      BEGIN
       SELECT account_id INTO v_dummy_id
       FROM accounts
       WHERE account_id= LEAST(p_from_account_id, p_to_account_id)
       FOR UPDATE;
       
       SELECT account_id INTO v_dummy_id
       FROM accounts
       WHERE account_id=GREATEST(p_from_account_id, p_to_account_id)
       FOR UPDATE;
       EXCEPTION WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20020, 'Source or dedstination does not exist. ');
      END;
       
       SELECT status, balance, currency
       INTO v_from_status, v_from_balance, v_from_currency
       FROM accounts
       WHERE account_id=p_from_account_id
       FOR UPDATE;
     
      SELECT status, currency
        INTO v_to_status, v_to_currency
        FROM accounts
        WHERE account_id = p_to_account_id
        FOR UPDATE;
      
      IF UPPER(TRIM(v_from_status)) <> 'ACTIVE' OR UPPER(TRIM(v_to_status)) <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20020, 'Both accounts must be ACTIVE for a transfer.');
      END IF;
      
      IF v_from_balance < p_amount THEN
            RAISE_APPLICATION_ERROR(-20021, 'Insufficient funds for transfer.');
        END IF;
    
    IF UPPER(TRIM(v_to_currency))<>UPPER(TRIM(v_from_currency)) THEN
     BEGIN
       SELECT rate INTO v_rate
       FROM exchange_rates
       WHERE UPPER(TRIM(FROM_CURRENCY))=UPPER(TRIM(v_from_currency))
           AND UPPER(TRIM(to_currency))=UPPER(TRIM(v_to_currency));
        EXCEPTION WHEN NO_DATA_FOUND THEN
         RAISE_APPLICATION_ERROR(-20022, 'Exchange rate not found. ');
    END;
    END IF;
    
    v_converted_amount:= ROUND(p_amount*v_rate, 2);
    
    UPDATE accounts
        SET balance = balance - p_amount
        WHERE account_id = p_from_account_id;

    UPDATE accounts
    SET balance = balance + v_converted_amount
    WHERE account_id = p_to_account_id;

    INSERT INTO transactions (
            source_account_id, destination_account_id, amount, currency, transaction_type, status, description)
            VALUES (p_from_account_id, p_to_account_id, p_amount, v_from_currency, 'TRANSFER', 'SUCCESS',
            p_description || CASE 
                            WHEN v_rate <> 1 THEN 
                            ' (Converted: ' || v_converted_amount || ' ' || v_to_currency || ' @ ' || v_rate || ')'
                            ELSE '' 
                            END)
        RETURNING transaction_id INTO p_transaction_id;
        
        END sp_transfer;
END pkg_banking_engine;
/
