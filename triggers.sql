-- ============================================================================
-- IT5008 Project 3
-- Group 2 - Revised relational schema and deferred triggers

-- REVISIONS FROM PROJECT 2 / RESPONSE TO FEEDBACK
--
-- Added NOT NULL constraints to the following attributes:
--   company: address, postal_code
--   berth: longitude, latitude
--   ship: ship_name, length_m, width_m
--   container: description
--
-- Separated the carried_on and occupies relationships from Container
-- into individual tables to follow the original ERD more closely
-- and support deferred enforcement of location constraints in P03.
--
-- Detailed explanations of the changes are provided in the
-- comments preceding the respective CREATE TABLE statements


-- APPLICATION CONSTRAINTS TO BE ENFORCED BY TRIGGERS
--
-- The following constraints cannot be fully enforced using
-- only the five basic SQL constraint types in the revised schema:
--
-- 1. Every container must be located on a ship or in a yard.
--    A container cannot exist without a location.
--
-- 2. A container cannot be both on a ship and in a yard.
--    This exclusive OR (XOR) constraint was previously enforced
--    using CHECK in P02. As carried_on and occupies are now
--    separate tables, it will be enforced by a deferrable trigger.
--
-- 3. A container's occupied tier must not exceed the max_tier
--    of its yard type. This requires checking related tables.
--
-- 4. Containers must be stacked sequentially from tier 1.
--    Every occupied tier above 1 must have an occupied
--    position directly below it in the same yard, bay and row.
--
-- These four constraints will be enforced by deferrable
-- constraint triggers, validated at transaction end.
--
-- Other constraints, including company code consistency,
-- position number validity, and relationship cardinalities,
-- are already enforced using PRIMARY KEY, FOREIGN KEY,
-- NOT NULL, UNIQUE and CHECK constraints.



-- Country may exist without any cities (independent entity).
-- The primary key cannot be deferrable because it is referenced
-- by a foreign key in City (PostgreSQL restriction).
CREATE TABLE country (
    country_name VARCHAR(100) PRIMARY KEY
);


-- City is a weak entity identified by (country_name, city_name).
-- Both attributes were already NOT NULL in P02, so no changes are needed.
-- The primary key remains non-deferrable because it is referenced by Company.
-- Added ON UPDATE CASCADE and ON DELETE CASCADE to fulfill P03 requirements.
CREATE TABLE city (
    country_name VARCHAR(100) NOT NULL,
    city_name    VARCHAR(100) NOT NULL,

    PRIMARY KEY (country_name, city_name),
    FOREIGN KEY (country_name)
        REFERENCES country(country_name)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED
);



-- Added NOT NULL to address and postal_code to address P02 feedback,
-- as company details are required by the specification.
-- The primary key remains non-deferrable because it is referenced by Container.
-- Added ON UPDATE CASCADE and ON DELETE CASCADE to fulfill P03 requirements.

CREATE TABLE company (
    company_code VARCHAR(3) PRIMARY KEY,
    company_name VARCHAR(200) NOT NULL,
    address      VARCHAR(200) NOT NULL,
    postal_code  VARCHAR(20) NOT NULL,
    country_name VARCHAR(100) NOT NULL,
    city_name    VARCHAR(100) NOT NULL,

    FOREIGN KEY (country_name, city_name)
        REFERENCES city(country_name, city_name)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED
);

-- No changes from P02, as max_tier is already NOT NULL and
-- CHECK (max_tier >= 1) ensures it is a positive integer (natural number).
-- The CHECK constraint cannot be deferred in PostgreSQL.
-- The primary key remains non-deferrable because it is referenced by Yard.

CREATE TABLE yard_type (
    yard_type_name VARCHAR(50) PRIMARY KEY,
    max_tier      INTEGER NOT NULL,

    CHECK (max_tier >= 1)
);



-- The primary key remains non-deferrable because it is referenced by Yard Position.
-- Added ON UPDATE CASCADE and ON DELETE CASCADE to fulfill P03 requirements.

CREATE TABLE yard (
    yard_code      VARCHAR(50) PRIMARY KEY,
    yard_type_name VARCHAR(50) NOT NULL,

    FOREIGN KEY (yard_type_name)
        REFERENCES yard_type(yard_type_name)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED
);

-- Yard Position is a weak entity identified by (yard_code, bay_number, row_number, tier_number).
-- The primary key remains non-deferrable because it is referenced by Occupies.
-- CHECK constraints ensure bay and row are non-negative integers (as P02 uses 0),
-- while tier must be a positive integer starting from 1.
-- Added ON UPDATE CASCADE and ON DELETE CASCADE to fulfill P03 requirements.

CREATE TABLE yard_position (
    yard_code   VARCHAR(50) NOT NULL,
    bay_number  INTEGER NOT NULL,
    row_number  INTEGER NOT NULL,
    tier_number INTEGER NOT NULL,

    PRIMARY KEY (yard_code, bay_number, row_number, tier_number),

    FOREIGN KEY (yard_code)
        REFERENCES yard(yard_code)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED,

    CHECK (bay_number >= 0),
    CHECK (row_number >= 0),
    CHECK (tier_number >= 1)
);


-- Added NOT NULL to longitude and latitude to address P02 feedback,
-- as each berth must have a recorded position according to the specification.
-- The primary key remains non-deferrable because it is referenced by Ship.
-- Berth codes remain VARCHAR(50) as P02 uses codes such as B1 and B2.

CREATE TABLE berth (
    berth_code VARCHAR(50) PRIMARY KEY,
    longitude  NUMERIC(8,5) NOT NULL,
    latitude   NUMERIC(8,5) NOT NULL
);

-- Added NOT NULL to ship_name, length_m, and width_m to address P02 feedback,
-- as ship details are required by the specification.
-- Changed IMO and call_sign UNIQUE constraints to DEFERRABLE INITIALLY DEFERRED.
-- The primary key remains non-deferrable because it is referenced by Carried On.
-- Added ON UPDATE CASCADE and ON DELETE CASCADE to fulfill P03 requirements.
-- Retained the UNIQUE constraint on berth_code to ensure at most one ship per berth.
-- Retained CHECK constraints to ensure positive ship dimensions.

CREATE TABLE ship (
    mmsi       CHAR(9) PRIMARY KEY,
    imo        CHAR(7) NOT NULL,
    call_sign  VARCHAR(50) NOT NULL,
    ship_name  VARCHAR(50) NOT NULL,
    length_m   NUMERIC(8,2) NOT NULL,
    width_m    NUMERIC(8,2) NOT NULL,
    berth_code VARCHAR(50) NOT NULL,

    UNIQUE (imo) DEFERRABLE INITIALLY DEFERRED,
    UNIQUE (call_sign) DEFERRABLE INITIALLY DEFERRED,
    UNIQUE (berth_code) DEFERRABLE INITIALLY DEFERRED,

    FOREIGN KEY (berth_code)
        REFERENCES berth(berth_code)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED,

    CHECK (length_m > 0),
    CHECK (width_m > 0)
);

-- Added NOT NULL to description to address P02 feedback.
-- Container (revised ERD translation):
-- The carried_on and occupies relationships are separated from Container
-- to follow the original ERD more closely and allow the location constraints
-- to be enforced by deferrable triggers at transaction end.

CREATE TABLE container (
    iso_code     CHAR(11) PRIMARY KEY,
    description  TEXT NOT NULL,
    company_code VARCHAR(3) NOT NULL,

    FOREIGN KEY (company_code)
        REFERENCES company(company_code)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED,

    CHECK (SUBSTRING(iso_code FROM 1 FOR 3) = company_code)
);

-- Represents the carried_on relationship in the ERD.
-- Each container can be carried by 0 or 1 ship (0,1).
-- Each ship can carry 0 or many containers (0,n).
-- Exclusive location is enforced by a deferrable trigger.

CREATE TABLE carried_on (
    iso_code  CHAR(11) NOT NULL,
    ship_mmsi CHAR(9) NOT NULL,

    PRIMARY KEY (iso_code) DEFERRABLE INITIALLY DEFERRED,

    FOREIGN KEY (iso_code)
        REFERENCES container(iso_code)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED,

    FOREIGN KEY (ship_mmsi)
        REFERENCES ship(mmsi)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED
);

-- Represents the occupies relationship in the ERD.
-- Each container can occupy 0 or 1 yard position (0,1).
-- Each yard position can be occupied by 0 or 1 container (0,1).
-- Location and stacking constraints are enforced by deferrable triggers.

CREATE TABLE occupies (
    iso_code    CHAR(11) NOT NULL,
    yard_code   VARCHAR(50) NOT NULL,
    bay_number  INTEGER NOT NULL,
    row_number  INTEGER NOT NULL,
    tier_number INTEGER NOT NULL,

    PRIMARY KEY (iso_code) DEFERRABLE INITIALLY DEFERRED,

    FOREIGN KEY (iso_code)
        REFERENCES container(iso_code)
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED,

    FOREIGN KEY (yard_code, bay_number, row_number, tier_number)
        REFERENCES yard_position(
            yard_code, bay_number, row_number, tier_number
        )
        ON UPDATE CASCADE
        ON DELETE CASCADE
        DEFERRABLE INITIALLY DEFERRED,

    UNIQUE (yard_code, bay_number, row_number, tier_number)
    DEFERRABLE INITIALLY DEFERRED
);





-- ============================================================
-- 1. Every container must have a location.
-- ============================================================

CREATE OR REPLACE FUNCTION shipnoryard()
RETURNS TRIGGER AS $$
BEGIN
    IF EXISTS (
        SELECT ct.iso_code
        FROM container ct
        LEFT JOIN carried_on co
            ON ct.iso_code = co.iso_code
        LEFT JOIN occupies op
            ON ct.iso_code = op.iso_code
        WHERE co.iso_code IS NULL
          AND op.iso_code IS NULL
    )
    THEN
        RAISE EXCEPTION
            'Violation 1: Container has neither a ship nor a yard location';
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;


CREATE CONSTRAINT TRIGGER ctshipnoryard
AFTER INSERT ON container
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION shipnoryard();


CREATE CONSTRAINT TRIGGER coshipnoryard
AFTER DELETE OR UPDATE OF iso_code ON carried_on
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION shipnoryard();


CREATE CONSTRAINT TRIGGER opshipnoryard
AFTER DELETE OR UPDATE OF iso_code ON occupies
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION shipnoryard();


-- ============================================================
-- 2. A container cannot be both on a ship and in a yard.
-- Together with constraint 1, this ensures exactly one location.
-- ============================================================

CREATE OR REPLACE FUNCTION shiporyard()
RETURNS TRIGGER AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM carried_on co
        INNER JOIN occupies op
            ON co.iso_code = op.iso_code
    )
    THEN
        RAISE EXCEPTION
            'Violation 2: Container cannot be both on a ship and in a yard';
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;


CREATE CONSTRAINT TRIGGER coshiporyard
AFTER INSERT OR UPDATE OF iso_code ON carried_on
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION shiporyard();


CREATE CONSTRAINT TRIGGER opshiporyard
AFTER INSERT OR UPDATE OF iso_code ON occupies
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION shiporyard();


-- ============================================================
-- 3. An occupied tier must not exceed the yard's maximum tier.
-- ============================================================

CREATE OR REPLACE FUNCTION ctmaxtier()
RETURNS TRIGGER AS $$
BEGIN
    IF EXISTS (
        SELECT op.iso_code
        FROM occupies op
        INNER JOIN yard yd
            ON op.yard_code = yd.yard_code
        INNER JOIN yard_type yt
            ON yd.yard_type_name = yt.yard_type_name
        WHERE op.tier_number > yt.max_tier
    )
    THEN
        RAISE EXCEPTION
            'Violation 3: Container exceeds the maximum tier of its yard';
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;


CREATE CONSTRAINT TRIGGER opmaxtier
AFTER INSERT OR UPDATE OF yard_code, tier_number ON occupies
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION ctmaxtier();


CREATE CONSTRAINT TRIGGER yardmaxtier
AFTER UPDATE OF yard_type_name ON yard
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION ctmaxtier();


CREATE CONSTRAINT TRIGGER yardtypemaxtier
AFTER UPDATE OF max_tier ON yard_type
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION ctmaxtier();


-- ============================================================
-- 4. Every container above tier 1 must have another container
-- directly below it in the same yard, bay and row.
-- ============================================================

CREATE OR REPLACE FUNCTION nofloating()
RETURNS TRIGGER AS $$
BEGIN
    IF EXISTS (
        SELECT op.iso_code
        FROM occupies op
        WHERE op.tier_number > 1
          AND NOT EXISTS (
              SELECT 1
              FROM occupies op2
              WHERE op2.yard_code = op.yard_code
                AND op2.bay_number = op.bay_number
                AND op2.row_number = op.row_number
                AND op2.tier_number = op.tier_number - 1
          )
    )
    THEN
        RAISE EXCEPTION
            'Violation 4: Floating containers are not allowed';
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;


CREATE CONSTRAINT TRIGGER opnofloating
AFTER INSERT
   OR DELETE
   OR UPDATE OF yard_code, bay_number, row_number, tier_number
ON occupies
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION nofloating();



-- AI Usage Declaration:
-- We used ChatGPT to review SQL syntax, check the consistency of our
-- schema and trigger implementations, and improve the clarity of comments
-- and explanations. We independently reviewed and validated the final
-- implementation and are responsible for the correctness and quality
-- of the submitted work.