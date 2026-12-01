// 1. Load users
LOAD CSV WITH HEADERS FROM 'file:///users.csv' AS row
MERGE (u:User {userId: toInteger(row.userId)})
SET u.gender = row.gender,
    u.age = toInteger(row.age),
    u.occupation = toInteger(row.occupation),
    u.zipCode = row.zipCode;

// 2. Load movies
LOAD CSV WITH HEADERS FROM 'file:///movies.csv' AS row
MERGE (m:Movie {movieId: toInteger(row.movieId)})
SET m.title = substring(row.title, 0, size(row.title) - 7),
    m.year = toInteger(substring(row.title, size(row.title) - 5, 4));

// 3. Load genres
LOAD CSV WITH HEADERS FROM 'file:///movies.csv' AS row
UNWIND split(row.genres, '|') AS genre
MERGE (g:Genre {name: genre});

// 4. Create indexes
CREATE INDEX user_id_index IF NOT EXISTS
FOR (u:User) ON (u.userId);

CREATE INDEX movie_id_index IF NOT EXISTS
FOR (m:Movie) ON (m.movieId);

CREATE INDEX genre_name_index IF NOT EXISTS
FOR (g:Genre) ON (g.name);

// 5. Load HAS_GENRE relationships
LOAD CSV WITH HEADERS FROM 'file:///movies.csv' AS row
MATCH (m:Movie {movieId: toInteger(row.movieId)})
UNWIND split(row.genres, '|') AS genre
MATCH (g:Genre {name: genre})
MERGE (m)-[:HAS_GENRE]->(g);

// 6. Load RATED relationships
CALL apoc.periodic.iterate(
    "LOAD CSV WITH HEADERS FROM 'file:///ratings.csv' AS row
     RETURN row",

    "MATCH (u:User {userId: toInteger(row.userId)})
     MATCH (m:Movie {movieId: toInteger(row.movieId)})
     MERGE (u)-[r:RATED]->(m)
     SET r.rating = toInteger(row.rating),
         r.timestamp = toInteger(row.timestamp)",

    {batchSize: 10000, parallel: false}
)
YIELD batches, total, failedBatches, failedOperations, errorMessages
RETURN batches, total, failedBatches, failedOperations, errorMessages;

// 7. Verify data
MATCH (u:User) RETURN count(u) AS users;

MATCH (m:Movie) RETURN count(m) AS movies;

MATCH (g:Genre) RETURN count(g) AS genres;

MATCH ()-[r:RATED]->() RETURN count(r) AS ratings;

MATCH ()-[r:HAS_GENRE]->() RETURN count(r) AS movieGenres;