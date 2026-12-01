// 1. Find supernodes
MATCH (n)
WITH n, COUNT { (n)--() } AS degree
RETURN labels(n)[0] AS nodeType,
       coalesce(n.title, n.name, toString(n.userId)) AS nodeName,
       degree
ORDER BY degree DESC
LIMIT 20;


// 2. Find genre supernodes
MATCH (g:Genre)
RETURN g.name AS genre,
       COUNT { (g)<-[:HAS_GENRE]-(:Movie) } AS degree
ORDER BY degree DESC;


// 3. Degree statistics by node type
MATCH (n)
WITH labels(n)[0] AS nodeType,
     COUNT { (n)--() } AS degree
RETURN nodeType,
       count(*) AS nodesCount,
       round(avg(degree), 2) AS avgDegree,
       min(degree) AS minDegree,
       max(degree) AS maxDegree
ORDER BY maxDegree DESC;


