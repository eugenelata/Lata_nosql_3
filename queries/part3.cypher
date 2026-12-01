// Query 1. Thrillers with average rating above 4.0
MATCH (m:Movie)-[:HAS_GENRE]->(g:Genre {name: 'Thriller'})
MATCH (m)<-[r:RATED]-(:User)
WITH m, avg(r.rating) AS avgRating, count(r) AS ratingsCount
WHERE avgRating > 4.0
RETURN m.title AS movie,
       m.year AS year,
       round(avgRating, 2) AS avgRating,
       ratingsCount
ORDER BY avgRating DESC;


// Query 2. Users with more than 50 maximum ratings
MATCH (u:User)-[r:RATED]->(m:Movie)
WHERE r.rating = 5
WITH u, count(DISTINCT m) AS moviesCount
WHERE moviesCount > 50
RETURN u.userId AS userId,
       moviesCount
ORDER BY moviesCount DESC;


// Query 3. Common highly rated movies
MATCH (u1:User {userId: 1})-[r1:RATED]->(m:Movie)
      <-[r2:RATED]-(u2:User {userId: 2})
WHERE r1.rating >= 4 AND r2.rating >= 4
RETURN m.title AS movie,
       m.year AS year,
       r1.rating AS user1Rating,
       r2.rating AS user2Rating
ORDER BY movie;


// Query 4. Average rating by genre
MATCH (:User)-[r:RATED]->(m:Movie)-[:HAS_GENRE]->(g:Genre)
RETURN g.name AS genre,
       round(avg(r.rating), 2) AS avgRating,
       count(r) AS ratingsCount
ORDER BY avgRating DESC;


// Query 5. Movie recommendations
MATCH (u:User {userId: 1})-[r1:RATED]->(m:Movie)
      <-[r2:RATED]-(similar:User)
WHERE r1.rating >= 4 AND r2.rating >= 4
  AND u <> similar

WITH u, similar, count(DISTINCT m) AS commonMovies
WHERE commonMovies >= 5

MATCH (similar)-[r:RATED]->(rec:Movie)
WHERE r.rating >= 4
  AND NOT (u)-[:RATED]->(rec)

RETURN rec.title AS movie,
       rec.year AS year,
       count(DISTINCT similar) AS recommendedBy,
       round(avg(r.rating), 2) AS avgRating
ORDER BY recommendedBy DESC, avgRating DESC
LIMIT 10;


// Query 6. Shortest path between two users
MATCH (u1:User {userId: 1}), (u2:User {userId: 2})
MATCH p = shortestPath((u1)-[:RATED*]-(u2))
RETURN p, length(p) AS pathLength;


