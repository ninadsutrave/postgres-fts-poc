-- ============================================================================
-- PostgreSQL Full-Text Search POC - Database Migration
-- ============================================================================
-- This file contains all database schema, seed data, and search function setup
-- Used by setup-local.sh and setup-docker.sh
-- ============================================================================
-- NOTE: Database should be created before running this migration
--       Use: CREATE DATABASE search_poc;
-- ============================================================================

-- ============================================================================
-- DROP EXISTING OBJECTS (for clean reinstall)
-- ============================================================================

-- Drop function first (depends on materialized view)
DROP FUNCTION IF EXISTS search_products_poc(TEXT, INTEGER) CASCADE;

-- Drop materialized view and its indexes
DROP MATERIALIZED VIEW IF EXISTS product_search_mv CASCADE;

-- Drop tables (CASCADE will drop dependent objects like indexes, foreign keys)
DROP TABLE IF EXISTS product_reviews CASCADE;
DROP TABLE IF EXISTS product_variants CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS venues CASCADE;
DROP TABLE IF EXISTS categories CASCADE;

-- Drop extensions (optional - comment out if you want to keep them)
-- DROP EXTENSION IF EXISTS pg_trgm CASCADE;
-- DROP EXTENSION IF EXISTS pg_prewarm CASCADE;

-- ============================================================================
-- CREATE DATABASE (uncomment if running manually)
-- ============================================================================
-- CREATE DATABASE search_poc;
-- \c search_poc

-- ============================================================================
-- ENABLE EXTENSIONS
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS pg_prewarm;

-- Optimize settings
SET work_mem = '50MB';

-- ============================================================================
-- CREATE TABLES
-- ============================================================================

CREATE TABLE categories (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    slug VARCHAR(100) NOT NULL UNIQUE,
    description TEXT
);

CREATE TABLE venues (
    id SERIAL PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    city VARCHAR(100) NOT NULL,
    country VARCHAR(100) NOT NULL,
    description TEXT,
    capacity INTEGER
);

CREATE TABLE products (
    id SERIAL PRIMARY KEY,
    title VARCHAR(300) NOT NULL,
    slug VARCHAR(300) NOT NULL UNIQUE,
    category_id INTEGER REFERENCES categories(id),
    venue_id INTEGER REFERENCES venues(id),
    description TEXT NOT NULL,  -- Large paragraphs with detailed descriptions
    highlights TEXT[],
    status VARCHAR(20) DEFAULT 'ACTIVE',
    base_price NUMERIC(10,2)
);

CREATE TABLE product_variants (
    id SERIAL PRIMARY KEY,
    product_id INTEGER REFERENCES products(id) ON DELETE CASCADE,
    name VARCHAR(200) NOT NULL,
    description TEXT,
    price NUMERIC(10,2) NOT NULL
);

CREATE TABLE product_reviews (
    id SERIAL PRIMARY KEY,
    product_id INTEGER REFERENCES products(id) ON DELETE CASCADE,
    reviewer_name VARCHAR(100),
    rating INTEGER CHECK (rating >= 1 AND rating <= 5),
    review_text TEXT
);

-- ============================================================================
-- SEED DATA: Categories
-- ============================================================================

INSERT INTO categories (name, slug, description) VALUES
('Cricket', 'cricket', 'Experience thrilling cricket matches including Test, ODI, T20, World Cup and IPL tournaments.'),
('Football', 'football', 'Watch live football from Premier League, La Liga, Champions League and international competitions.'),
('Formula 1', 'formula-1', 'Feel the adrenaline of F1 racing with exclusive paddock access and driver meet-and-greets.'),
('Tennis', 'tennis', 'Attend Grand Slam tournaments including Wimbledon, US Open, French Open and Australian Open.'),
('Rugby', 'rugby', 'Experience rugby union and league matches including Six Nations and World Cup.'),
('Basketball', 'basketball', 'Watch NBA games, EuroLeague championships and FIBA World Cup with VIP experiences.'),
('Golf', 'golf', 'Attend major golf tournaments including The Masters and Ryder Cup with exclusive hospitality.'),
('Holiday Packages', 'holidays', 'Luxury travel packages combining sports events with cultural experiences.');

-- ============================================================================
-- SEED DATA: Venues
-- ============================================================================

INSERT INTO venues (name, city, country, description, capacity) VALUES
('Lord''s Cricket Ground', 'London', 'United Kingdom', 'Known as the Home of Cricket, established 1814, hosts major international matches and the MCC Museum.', 28000),
('Melbourne Cricket Ground', 'Melbourne', 'Australia', 'Iconic stadium since 1853, capacity 100,000, hosts Boxing Day Test and World Cup finals.', 100024),
('Wankhede Stadium', 'Mumbai', 'India', 'Built 1975, famous for hosting 2011 Cricket World Cup final where India defeated Sri Lanka.', 33108),
('Old Trafford', 'Manchester', 'United Kingdom', 'Home of Manchester United since 1910, known as Theatre of Dreams, capacity 74,879.', 74879),
('Camp Nou', 'Barcelona', 'Spain', 'Europe''s largest stadium, home to FC Barcelona since 1957, witnessed legends like Messi.', 99354),
('Monaco Circuit', 'Monte Carlo', 'Monaco', 'F1''s most prestigious race since 1929, features Casino Square and famous tunnel.', 37000),
('Silverstone', 'Silverstone', 'United Kingdom', 'Hosted first F1 race in 1950, features legendary Copse and Maggotts-Becketts corners.', 140000),
('Wimbledon', 'London', 'United Kingdom', 'Tennis''s oldest tournament since 1877, famous for grass courts and traditions.', 42000),
('Arthur Ashe Stadium', 'New York', 'United States', 'World''s largest tennis stadium, hosts US Open with retractable roof.', 23771),
('Augusta National', 'Augusta', 'United States', 'Home to The Masters since 1934, one of golf''s most exclusive clubs.', 10000);

-- ============================================================================
-- SEED DATA: Products (10,000 realistic products)
-- ============================================================================

DO $$
DECLARE
    i INTEGER;
    cat_id INTEGER;
    venue_id INTEGER;
    events TEXT[] := ARRAY['World Cup', 'Championship', 'Grand Prix', 'Finals', 'Tournament', 'Masters', 'Series'];
    experiences TEXT[] := ARRAY['VIP Experience', 'Premium Package', 'Hospitality Suite', 'Platinum Access', 'Executive Box'];
    desc_variants TEXT[] := ARRAY[
        'Experience the ultimate thrill with front-row action and breathtaking views',
        'Witness incredible moments in luxury comfort with world-class amenities',
        'Enjoy spectacular entertainment with premium service and gourmet dining',
        'Immerse yourself in unforgettable sporting excellence and championship glory',
        'Celebrate amazing performances with exclusive backstage access and VIP treatment',
        'Feel the excitement with exceptional hospitality and personalized service',
        'Join the elite crowd with prestigious seating and luxury facilities'
    ];
    long_desc_variants TEXT[] := ARRAY[
        'Welcome to an extraordinary sporting experience with exclusive VIP access, premium seating, gourmet cuisine, and unlimited beverages. Meet legends, enjoy behind-the-scenes tours, and create lifetime memories. Our package includes priority parking, fast-track entry, and dedicated concierge service throughout your visit.',
        'Indulge in the finest hospitality with our all-inclusive package featuring champagne service, five-star catering, and dedicated personal assistants. Access restricted areas and mingle with athletes. Enjoy pre-match receptions with complimentary drinks and post-event celebrations.',
        'Our platinum experience offers unparalleled panoramic views from the best seats, luxury lounge access with comfortable sofas, and complimentary premium drinks including wine and spirits. Enjoy pre-event receptions and post-event celebrations with fellow enthusiasts and special guests.',
        'Join us for an exceptional journey featuring private chauffeur transfers, multi-course gourmet meals prepared by celebrity chefs, and exclusive limited-edition merchandise. Perfect for corporate entertainment, client hospitality, or special milestone celebrations.',
        'Discover the pinnacle of sports hospitality with our executive package designed for discerning guests. Features include priority fast-track entry, valet premium parking, luxury padded seating, and unlimited access to private air-conditioned lounges with premium food and beverages.',
        'Experience world-class service with our ultimate VIP package including meet-and-greet opportunities, signed memorabilia, photo opportunities, and access to press conference areas. Enjoy fine dining with curated wine pairings and premium champagne.',
        'Enjoy an unforgettable day with our comprehensive package featuring stadium tours, exclusive merchandise, comfortable seating, complimentary refreshments, and souvenir programs. Perfect for families and groups seeking a memorable experience.'
    ];
BEGIN
    FOR i IN 1..10000 LOOP
        SELECT id INTO cat_id FROM categories ORDER BY RANDOM() LIMIT 1;
        SELECT id INTO venue_id FROM venues ORDER BY RANDOM() LIMIT 1;
        
        INSERT INTO products (title, slug, category_id, venue_id, description, highlights, status, base_price)
        SELECT
            (SELECT name FROM categories WHERE id = cat_id) || ' ' || 
            events[1 + floor(random() * array_length(events, 1))] || ' ' ||
            experiences[1 + floor(random() * array_length(experiences, 1))] || ' 2025',
            'product-' || i || '-' || (SELECT slug FROM categories WHERE id = cat_id),
            cat_id,
            venue_id,
            -- Combine into one large description field
            desc_variants[1 + floor(random() * array_length(desc_variants, 1))] || ' at ' || 
            (SELECT name FROM venues WHERE id = venue_id) || '. ' ||
            long_desc_variants[1 + floor(random() * array_length(long_desc_variants, 1))],
            CASE (i % 7)
                WHEN 0 THEN ARRAY['Premium seating', 'VIP lounge access', 'Gourmet dining', 'Meet & greet', 'Exclusive merchandise']
                WHEN 1 THEN ARRAY['Front-row seats', 'Champagne service', 'Five-star catering', 'Priority entry', 'Complimentary parking']
                WHEN 2 THEN ARRAY['Luxury box seating', 'Private lounge', 'Premium beverages', 'Concierge service', 'Souvenir program']
                WHEN 3 THEN ARRAY['Executive seating', 'All-inclusive drinks', 'Buffet dining', 'Fast-track entry', 'Gift package']
                WHEN 4 THEN ARRAY['Platinum seats', 'Lounge access', 'Fine dining', 'Photo opportunities', 'Signed memorabilia']
                WHEN 5 THEN ARRAY['Premium access', 'VIP hospitality', 'Gourmet meals', 'Behind-scenes tour', 'Limited edition merchandise']
                ELSE ARRAY['Best seats', 'Luxury amenities', 'Premium food', 'Exclusive access', 'Special gifts']
            END,
            CASE WHEN random() < 0.9 THEN 'ACTIVE' ELSE 'INACTIVE' END,
            ROUND((500 + random() * 9500)::NUMERIC, 2);
    END LOOP;
END $$;

-- ============================================================================
-- SEED DATA: Variants & Reviews
-- ============================================================================

-- Insert varied variants with searchable keywords
INSERT INTO product_variants (product_id, name, description, price)
SELECT 
    id, 
    CASE (id % 4)
        WHEN 0 THEN 'Standard Package'
        WHEN 1 THEN 'Family Bundle'
        WHEN 2 THEN 'Corporate Package'
        ELSE 'Group Experience'
    END,
    CASE (id % 4)
        WHEN 0 THEN 'Great value with premium seating and hospitality access. Perfect for first-time visitors.'
        WHEN 1 THEN 'Family-friendly package with kids activities, comfortable seating, and special meals.'
        WHEN 2 THEN 'Corporate entertainment package ideal for client meetings and team building events.'
        ELSE 'Group experience with private area, dedicated service, and customizable options.'
    END,
    base_price 
FROM products;

INSERT INTO product_variants (product_id, name, description, price)
SELECT 
    id, 
    'VIP Package', 
    'Front-row seating, fine dining, champagne service, and exclusive meet-and-greet access with athletes.',
    base_price * 1.5 
FROM products;

INSERT INTO product_reviews (product_id, reviewer_name, rating, review_text)
SELECT 
    p.id,
    CASE floor(random() * 5)
        WHEN 0 THEN 'John Smith'
        WHEN 1 THEN 'Sarah Johnson'
        WHEN 2 THEN 'Michael Chen'
        WHEN 3 THEN 'Emma Wilson'
        ELSE 'David Brown'
    END,
    (4 + floor(random() * 2))::INTEGER,
    'This was an unforgettable experience! The organization was impeccable, hospitality was luxurious, and our seats provided perfect views. ' ||
    'The meet and greet was a highlight. Highly recommend to any sports fan!'
FROM products p
WHERE random() < 0.3;

-- ============================================================================
-- CREATE MATERIALIZED VIEW FOR SEARCH
-- ============================================================================

CREATE MATERIALIZED VIEW product_search_mv AS
SELECT 
    p.id,
    p.title,
    p.slug,
    c.name as category_name,
    v.name as venue_name,
    v.city as venue_city,
    v.country as venue_country,
    to_tsvector('english',
        COALESCE(p.title, '') || ' ' ||
        COALESCE(p.description, '') || ' ' ||
        COALESCE(array_to_string(p.highlights, ' '), '') || ' ' ||
        COALESCE(c.name, '') || ' ' ||
        COALESCE(c.description, '') || ' ' ||
        COALESCE(v.name, '') || ' ' ||
        COALESCE(v.city, '') || ' ' ||
        COALESCE(v.country, '') || ' ' ||
        COALESCE((SELECT string_agg(name || ' ' || description, ' ') FROM product_variants pv WHERE pv.product_id = p.id), '') || ' ' ||
        COALESCE((SELECT string_agg(review_text, ' ') FROM product_reviews pr WHERE pr.product_id = p.id), '')
    ) AS search_vector,
    LOWER(COALESCE(p.title, '') || ' ' || COALESCE(c.name, '') || ' ' || COALESCE(v.name, '')) AS fuzzy_text,
    COALESCE((SELECT MIN(price) FROM product_variants pv WHERE pv.product_id = p.id), p.base_price) as min_price,
    COALESCE((SELECT MAX(price) FROM product_variants pv WHERE pv.product_id = p.id), p.base_price) as max_price,
    (SELECT COUNT(*) FROM product_reviews pr WHERE pr.product_id = p.id) as review_count,
    (SELECT AVG(rating)::NUMERIC(3,2) FROM product_reviews pr WHERE pr.product_id = p.id) as avg_rating
FROM products p
LEFT JOIN categories c ON c.id = p.category_id
LEFT JOIN venues v ON v.id = p.venue_id
WHERE p.status = 'ACTIVE';

-- Create GIN indexes
CREATE INDEX idx_search_vector ON product_search_mv USING GIN(search_vector);
CREATE INDEX idx_fuzzy_text_trgm ON product_search_mv USING GIN(fuzzy_text gin_trgm_ops);

-- Create GiST index for word_similarity (better for typo matching)
CREATE INDEX idx_fuzzy_text_gist ON product_search_mv USING GIST(fuzzy_text gist_trgm_ops);

-- Pre-warm cache
SELECT pg_prewarm('product_search_mv');

-- ============================================================================
-- CREATE SEARCH FUNCTION (Optimized with Early Returns)
-- ============================================================================

CREATE FUNCTION search_products_poc(
    search_term TEXT,
    result_limit INTEGER DEFAULT 20
)
RETURNS TABLE (
    id INTEGER,
    title TEXT,
    category TEXT,
    venue TEXT,
    match_type TEXT,
    score FLOAT,
    matched_in TEXT
) AS $$
DECLARE
    exact_count INTEGER;
    union_count INTEGER;
BEGIN
    -- Try exact/intersection match first (all words present)
    RETURN QUERY
    SELECT 
        psm.id::INTEGER,
        psm.title::TEXT,
        psm.category_name::TEXT,
        psm.venue_name::TEXT,
        'EXACT'::TEXT as match_type,
        ts_rank_cd(psm.search_vector, plainto_tsquery('english', search_term))::FLOAT as score,
        CASE
            WHEN psm.title ILIKE '%' || split_part(search_term, ' ', 1) || '%' THEN 'title'
            WHEN psm.category_name ILIKE '%' || split_part(search_term, ' ', 1) || '%' THEN 'category'
            WHEN psm.venue_name ILIKE '%' || split_part(search_term, ' ', 1) || '%' THEN 'venue'
            ELSE 'description/variant/review'
        END::TEXT as matched_in
    FROM product_search_mv psm
    WHERE psm.search_vector @@ plainto_tsquery('english', search_term)
    ORDER BY score DESC
    LIMIT result_limit;
    
    GET DIAGNOSTICS exact_count = ROW_COUNT;
    
    IF exact_count >= result_limit THEN
        RETURN;
    END IF;
    
    -- Try union match (any word present, for multi-word searches)
    RETURN QUERY
    SELECT 
        psm.id::INTEGER,
        psm.title::TEXT,
        psm.category_name::TEXT,
        psm.venue_name::TEXT,
        'UNION'::TEXT as match_type,
        ts_rank_cd(psm.search_vector, to_tsquery('english', regexp_replace(search_term, '\s+', ' | ', 'g')))::FLOAT as score,
        CASE
            WHEN psm.title ILIKE '%' || split_part(search_term, ' ', 1) || '%' THEN 'title'
            WHEN psm.category_name ILIKE '%' || split_part(search_term, ' ', 1) || '%' THEN 'category'
            ELSE 'variant/review'
        END::TEXT as matched_in
    FROM product_search_mv psm
    WHERE psm.search_vector @@ to_tsquery('english', regexp_replace(search_term, '\s+', ' | ', 'g'))
    AND psm.id NOT IN (
        SELECT psm2.id FROM product_search_mv psm2 
        WHERE psm2.search_vector @@ plainto_tsquery('english', search_term)
    )
    ORDER BY score DESC
    LIMIT (result_limit - exact_count);
    
    GET DIAGNOSTICS union_count = ROW_COUNT;
    
    IF (exact_count + union_count) >= result_limit THEN
        RETURN;
    END IF;
    
    -- Finally, try fuzzy search for typos
    RETURN QUERY
    SELECT 
        psm.id::INTEGER,
        psm.title::TEXT,
        psm.category_name::TEXT,
        psm.venue_name::TEXT,
        'FUZZY'::TEXT as match_type,
        word_similarity(LOWER(search_term), psm.fuzzy_text)::FLOAT as score,
        'title (typo)'::TEXT as matched_in
    FROM product_search_mv psm
    WHERE word_similarity(LOWER(search_term), psm.fuzzy_text) > 0.3
    AND psm.id NOT IN (
        SELECT psm2.id FROM product_search_mv psm2 
        WHERE psm2.search_vector @@ to_tsquery('english', regexp_replace(search_term, '\s+', ' | ', 'g'))
    )
    ORDER BY score DESC
    LIMIT (result_limit - exact_count - union_count);
END;
$$ LANGUAGE plpgsql STABLE;
