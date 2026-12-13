import { databaseOptions } from '../src/database.config';
describe('Week10 deployment configuration', () => {
 const original = { ...process.env };
 beforeEach(() => {
  process.env.NODE_ENV='development';
  process.env.DB_HOST='127.0.0.1';
  process.env.DB_USERNAME='test';
  process.env.DB_DATABASE='test';
  process.env.DB_PASSWORD='test';
  process.env.DB_PORT='3306';
  process.env.DB_SSL_CA='';
 });
 afterEach(() => { process.env={...original}; });
 it('keeps automatic schema synchronization and migrations disabled',()=>{
  const options=databaseOptions();
  expect(options.synchronize).toBe(false);
  expect(options.migrationsRun).toBe(false);
 });
 it('refuses production without a database password',()=>{
  process.env.NODE_ENV='production';process.env.DB_PASSWORD='';
  expect(()=>databaseOptions()).toThrow('Production requires DB_HOST and DB_PASSWORD');
 });
 it('refuses production without an RDS CA certificate',()=>{
  process.env.NODE_ENV='production';
  expect(()=>databaseOptions()).toThrow('Production requires DB_SSL_CA');
 });
});
