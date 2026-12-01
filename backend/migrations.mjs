import { readFile } from 'node:fs/promises';
import { createHash } from 'node:crypto';

export async function migrate(db, migrationsRoot) {
  const migrations=await Promise.all(['001_initial.sql','002_data_version.sql'].map(async (name,index)=>{
    const sql=await readFile(new URL(name,migrationsRoot),'utf8');
    return {version:index+1,sql,checksum:createHash('sha256').update(sql).digest('hex')};
  }));
  return db.transaction(async tx=>{
    await tx.query('SELECT pg_advisory_xact_lock($1)',[124615741]);
    await tx.query('CREATE TABLE IF NOT EXISTS schema_migrations (version INTEGER PRIMARY KEY, checksum TEXT NOT NULL)');
    const applied=(await tx.query('SELECT version,checksum FROM schema_migrations ORDER BY version')).rows;
    for(const [index,row] of applied.entries()) {
      const migration=migrations.find(m=>m.version===row.version);
      if(row.version!==index+1 || !migration || migration.checksum!==row.checksum) throw new Error('unknown, missing or changed migration '+row.version);
    }
    const pending = migrations.slice(applied.length);
    for (const migration of pending) {
      await tx.query(migration.sql);
      await tx.query('INSERT INTO schema_migrations(version,checksum) VALUES($1,$2)',[migration.version,migration.checksum]);
    }
    return pending.length;
  });
}
