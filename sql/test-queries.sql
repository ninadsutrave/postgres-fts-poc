-- ============================================================================
-- PostgreSQL Full-Text Search POC - Test Queries
-- ============================================================================
-- This file contains test queries to verify search functionality
-- Used by setup-local.sh and setup-docker.sh
-- ============================================================================

\timing on
\pset border 2

-- Test 1: 'Cricket World Cup' (Exact Match)
\echo ''
\echo 'Test 1: Cricket World Cup (Exact Match)'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
SELECT 
    id,
    substring(title from 1 for 40) as title,
    match_type,
    ROUND(score::numeric, 3) as score,
    matched_in
FROM search_products_poc('Cricket World Cup', 5);

-- Test 2: 'luxury champagne' (Union Match - OR logic)
\echo ''
\echo 'Test 2: luxury champagne (Union Match - OR logic)'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
SELECT 
    id,
    substring(title from 1 for 35) as title,
    match_type,
    ROUND(score::numeric, 3) as score,
    matched_in
FROM search_products_poc('luxury champagne', 5);

-- Test 3: 'Barcelona' (Location Search)
\echo ''
\echo 'Test 3: Barcelona (Location Search)'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
SELECT 
    id,
    substring(title from 1 for 35) as title,
    match_type,
    ROUND(score::numeric, 3) as score,
    matched_in
FROM search_products_poc('Barcelona', 5);

-- Test 4: 'impeccable' (Review Match)
\echo ''
\echo 'Test 4: impeccable (Review Match)'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
SELECT 
    id,
    substring(title from 1 for 35) as title,
    match_type,
    ROUND(score::numeric, 3) as score,
    matched_in
FROM search_products_poc('impeccable', 5);

-- Test 5: 'creket' (Fuzzy - typo for Cricket)
\echo ''
\echo 'Test 5: creket (Fuzzy - typo for Cricket)'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
SELECT 
    id,
    substring(title from 1 for 35) as title,
    match_type,
    ROUND(score::numeric, 3) as score,
    matched_in
FROM search_products_poc('creket', 5);
