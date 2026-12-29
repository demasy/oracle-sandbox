# AutoClaude Project Context

Generated at: 2026-12-29T13:59:58.881Z

---

# Project Context

## Workspace
- **Root**: /Users/Shared/data/projects/demasylabs/repo/github/demasy/github/oracle-sandbox
- **Type**: single
- **Last Updated**: 2026-12-29T13:59:30.061Z

## Statistics
- **Total Files**: 153
- **Estimated Lines**: 3170
- **Average File Size**: 9604984 bytes

## Languages
- **markdown**: 77408 files
- **json**: 31121 files
- **yaml**: 22936 files
- **shellscript**: 20069 files
- **sql**: 9083 files
- **html**: 8601 files
- **xml**: 2986 files
- **javascript**: 2867 files

## Project Structure
- **Main Languages**: Not detected
- **Frameworks**: None detected
- **Test Frameworks**: None detected
- **Build Tools**: None detected

## Configuration Files
- package.json


## NPM Dependencies
### Production
oracledb, cross-spawn, glob

### Development



## Largest Files
- libs/oracle/clients/instantclient_23_7/libociei.so (196820KB)
- libs/oracle/clients/instantclient_21_17/libociei.so (139373KB)
- libs/oracle/clients/instantclient_19_26/libociei.so (127516KB)
- libs/oracle/clients/instantclient-basic-linux.x64-23.7.0.25.01.zip (125429KB)
- libs/models/multilingual_e5_small.onnx (120138KB)
- libs/oracle/clients/instantclient_23_7/libclntsh.so.23.1 (93123KB)
- libs/oracle/SQLcl/sqlcl-latest.zip (89973KB)
- libs/oracle/clients/instantclient_21_17/libclntsh.so.21.1 (82306KB)
- libs/oracle/clients/instantclient-basic-linux.x64-21.17.0.0.0dbru.zip (81601KB)
- libs/oracle/clients/instantclient_19_26/libclntsh.so.19.1 (80786KB)


---

# Task Summary

## Overall Statistics
- **Total Tasks**: 0
- **Pending**: 0
- **In Progress**: 0
- **Completed**: 0
- **Failed**: 0

## Current Session
- **Session ID**: my8gtp8m-cv529yj
- **Started**: 2026-12-29T08:49:58.534Z
- **Tasks in Session**: 0

## Recent Tasks



---

## Unfinished Tasks
No unfinished tasks

---

## Recent Changes

### Git Status
```
 M .autoclaude/CLAUDE_CONTEXT.md
 M .autoclaude/cache/project-index.json
 M Dockerfile
 M docker-compose.yml
 M docs/cli/user-guide.md
 M src/builder/scripts/oracle/admin/ddl/install-utplsql.sh
 M src/builder/system/cli/sandbox-completion.bash
 M src/builder/system/cli/sandbox-completion.zsh
 M src/builder/system/cli/sandbox-config.sh
 M src/builder/system/cli/sandbox-help.sh
 M src/builder/system/cli/sandbox-resource-help.sh
 M src/builder/system/cli/sandbox-run.sh
 M src/builder/system/cli/sandbox.sh
?? src/builder/scripts/oracle/admin/ddl/run-utplsql.sh

```

### Recent Commits
```
52e2f66 chore: refresh autoclaude context and ignore example folder
479e93f chore: refresh autoclaude context and project index
c09ffa5 feat: add sandbox download/install/uninstall utplsql commands
4f183b2 chore: refresh autoclaude project index
a0e320e chore: refresh autoclaude context and ignore Untitled-1.json
5967a60 chore: ignore local scratch SQL and setup logs
7e463f0 chore: add autoclaude project config and helper scripts
515e358 feat: add sandbox download/install onnx-model commands
78b48d9 docs: add testing and automation guide for sample schemas
ea5c57c test: add sample schema test scripts

```

---

## Current File Context
# File Context: log.txt

- **Size**: 5988 bytes
- **Language**: Unknown
- **Last Modified**: 2026-12-29T13:22:47.246Z
- **Hash**: d499a2dc90c62b881bda5200b12ddb74


### Visible Content (first 50 lines)
```plaintext
docker compose build --no-cache

docker exec -it sandbox-oracle-server bash



Updated changes
-------------

docker compose build sandbox-oracle-server
docker compose up -d sandbox-oracle-server


sandbox download utplsql 

sandbox install utplsql --pdb ROKETTO_PDB


sql roketto/Roketto1986@//${SANDBOX_DB_HOST}:${SANDBOX_DB_PORT}/ROKETTO_PDB


sandbox run utplsql --pdb ROKETTO_PDB --user roketto --path roketto.ut_demo_calc --junit

SELECT * FROM TABLE(ut.run());

docker exec sandbox-oracle-server /opt/oracle/utplsql/cli/utPLSQL-cli/bin/utplsql run \
  roketto/Roketto1986@@//${SANDBOX_DB_HOST}:${SANDBOX_DB_PORT}/ROKETTO_PDB \
  -p=roketto.ut_demo_calc \
  -f=ut_documentation_reporter -s




sql -S system/Demasy1986@//192.168.1.110:1521/SANDBOX_PDB


SELECT username FROM dba_users WHERE username IN ('HR','OE','PM','SH') ORDER BY username;


sql -S hr/Demasy1986@//192.168.1.110:1521/SANDBOX_PDB


docker exec sandbox-oracle-server sql -S system/Demasy1986@//192.168.1.110:1521/SANDBOX_PDB <<< "SELECT username FROM dba_users WHERE username IN ('HR','OE','PM','SH') ORDER BY username;"

docker exec sandbox-oracle-server sql -S hr/Demasy1986@//192.168.1.110:1521/SANDBOX_PDB <<< "SELECT COUNT(*) as employee_count FROM employees;"



sql system/${SANDBOX_DB_PASSWORD}@//${SANDBOX_DB_HOST}:${SANDBOX_DB_PORT}/SANDBOX_PDB

```