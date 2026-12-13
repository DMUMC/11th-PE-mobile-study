const mysql = require('mysql2/promise');
const {randomBytes}=require('node:crypto');
const {writeFileSync,readFileSync}=require('node:fs');
const {resolve}=require('node:path');
(async()=>{
 const db=await mysql.createConnection({user:'root',socketPath:resolve('.runtime/mysql.sock'),multipleStatements:true});
 const password=randomBytes(24).toString('hex');
 await db.query('CREATE DATABASE IF NOT EXISTS week10_movielog CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci');
 const [rows]=await db.query("SELECT COUNT(*) n FROM information_schema.tables WHERE table_schema='week10_movielog'");
 if(rows[0].n===0){ await db.query('USE week10_movielog'); await db.query(readFileSync('work/week10-schema.sql','utf8')); }
 await db.query("CREATE USER IF NOT EXISTS 'week10_app'@'127.0.0.1' IDENTIFIED BY ?",[password]);
 await db.query("ALTER USER 'week10_app'@'127.0.0.1' IDENTIFIED BY ?",[password]);
 await db.query("GRANT SELECT,INSERT,UPDATE,DELETE ON week10_movielog.* TO 'week10_app'@'127.0.0.1'");
 writeFileSync('.env',`NODE_ENV=development\nHOST=127.0.0.1\nPORT=3010\nDB_HOST=127.0.0.1\nDB_PORT=3307\nDB_USERNAME=week10_app\nDB_PASSWORD=${password}\nDB_DATABASE=week10_movielog\nJWT_SECRET=${randomBytes(48).toString('hex')}\nCORS_ORIGINS=http://localhost:8080,http://127.0.0.1:8080\n`,{mode:0o600});
 await db.end();console.log('Isolated local database initialized. App user has DML only; schema synchronization disabled.');
})().catch(e=>{ console.error(e.code || 'Local DB setup failed'); process.exit(1); });
