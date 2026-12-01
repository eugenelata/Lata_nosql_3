// 1. Create movie-to-movie relationships
MATCH (m1:Movie)<-[r1:RATED]-(u:User)-[r2:RATED]->(m2:Movie)
WHERE r1.rating >= 4
  AND r2.rating >= 4
  AND m1.movieId < m2.movieId
WITH m1, m2, count(u) AS weight
WHERE COUNT { (m1)<-[:RATED]-() } > 20
  AND COUNT { (m2)<-[:RATED]-() } > 20
WITH m1, m2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (m1)-[co:CO_RATED]->(m2)
SET co.weight = weight;

// 2. Create movie graph projection
CALL gds.graph.project(
    'movieGraph',
    'Movie',
    {
        CO_RATED: {
            orientation: 'UNDIRECTED',
            properties: 'weight'
        }
    }
)
YIELD graphName, nodeCount, relationshipCount;


// 3. Run weighted PageRank
CALL gds.pageRank.stream('movieGraph', {
    maxIterations: 20,
    dampingFactor: 0.85,
    relationshipWeightProperty: 'weight'
})
YIELD nodeId, score
WITH gds.util.asNode(nodeId) AS m, score
RETURN m.title AS movie,
       m.year AS year,
       round(score, 4) AS pageRank
ORDER BY pageRank DESC
LIMIT 10;


// 4. Drop movie graph projection
CALL gds.graph.drop('movieGraph');


// 5. Delete temporary CO_RATED relationships
MATCH ()-[co:CO_RATED]->()
DELETE co;


// 6. Create user-to-user relationships
MATCH (u1:User)-[r1:RATED]->(m:Movie)<-[r2:RATED]-(u2:User)
WHERE r1.rating = 5
  AND r2.rating = 5
  AND u1.userId < u2.userId
WITH u1, u2, count(m) AS weight
WHERE weight >= 5
WITH u1, u2, weight
ORDER BY weight DESC
LIMIT 50000
MERGE (u1)-[sim:SIMILAR]->(u2)
SET sim.weight = weight;


// 7. Create user similarity graph projection
CALL gds.graph.project(
    'userSimilarity',
    'User',
    {
        SIMILAR: {
            orientation: 'UNDIRECTED',
            properties: 'weight'
        }
    }
)
YIELD graphName, nodeCount, relationshipCount;


// 8. Count isolated users
MATCH (u:User)
WHERE NOT (u)-[:SIMILAR]-()
RETURN count(u) AS isolatedUsers;


// 9. Run weighted Louvain
CALL gds.louvain.write('userSimilarity', {
    relationshipWeightProperty: 'weight',
    writeProperty: 'communityId',
    maxLevels: 10,
    maxIterations: 20
})
YIELD communityCount, modularity, modularities, nodePropertiesWritten
RETURN communityCount,
       round(modularity, 4) AS modularity,
       modularities,
       nodePropertiesWritten;


// 10. Find largest communities
MATCH (u:User)
WITH u.communityId AS communityId,
     count(u) AS communitySize
RETURN communityId, communitySize
ORDER BY communitySize DESC
LIMIT 10;


// 11. Top 3 genres per community
MATCH (u:User)
WITH u.communityId AS communityId,
     count(u) AS communitySize
WHERE communitySize > 1

MATCH (u:User {communityId: communityId})
      -[r:RATED]->(m:Movie)-[:HAS_GENRE]->(g:Genre)
WHERE r.rating = 5

WITH communityId, communitySize,
     g.name AS genre, count(r) AS ratingsCount
ORDER BY communityId, ratingsCount DESC, genre

WITH communityId, communitySize,
     collect({
         genre: genre,
         ratings: ratingsCount
     })[0..3] AS topGenres

RETURN communityId, communitySize, topGenres
ORDER BY communitySize DESC;


// 12. Select users from different communities
MATCH (u:User)
WHERE (u)-[:SIMILAR]-()
WITH u, COUNT { (u)-[:SIMILAR]-() } AS degree
ORDER BY degree DESC, u.userId
WITH u.communityId AS communityId,
     collect({
         userId: u.userId,
         degree: degree
     })[0] AS selectedUser
RETURN communityId,
       selectedUser.userId AS userId,
       selectedUser.degree AS degree
ORDER BY degree DESC;


// 13. Dijkstra shortest path
MATCH (source:User {userId: 4277}),
      (target:User {userId: 2909})
CALL gds.shortestPath.dijkstra.stream('userSimilarity', {
    sourceNode: source,
    targetNode: target
})
YIELD totalCost, nodeIds
RETURN source.userId AS sourceUser,
       target.userId AS targetUser,
       totalCost AS pathLength,
       size(nodeIds) - 2 AS intermediateUsers,
       [nodeId IN nodeIds |
           gds.util.asNode(nodeId).userId] AS userPath;


// 14. Average shortest path length
MATCH (u:User)
WHERE (u)-[:SIMILAR]-()
WITH collect(u) AS users

UNWIND range(1, 100) AS pair
WITH pair,
     users[toInteger(rand() * size(users))] AS source,
     users[toInteger(rand() * size(users))] AS target
WHERE source <> target

CALL {
    WITH source, target
    CALL gds.shortestPath.dijkstra.stream('userSimilarity', {
        sourceNode: source,
        targetNode: target
    })
    YIELD totalCost
    RETURN min(totalCost) AS pathLength
}

RETURN count(*) AS testedPairs,
       count(pathLength) AS connectedPairs,
       count(*) - count(pathLength) AS disconnectedPairs,
       round(avg(pathLength), 2) AS avgPathLength,
       min(pathLength) AS minPathLength,
       max(pathLength) AS maxPathLength;


// 15. Drop user graph projection
CALL gds.graph.drop('userSimilarity');

// 16. Delete temporary relationships
MATCH ()-[r:SIMILAR]->()
DELETE r;

// 17. Remove temporary community properties
MATCH (u:User)
REMOVE u.communityId;