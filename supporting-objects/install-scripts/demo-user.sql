begin
  insert into lib_users (email_address, password, first_name, last_name)
  select 'demo@ai-db-insights.dev',
         lib_crypto_pkg.hash('CHANGE_ME_BEFORE_INSTALL'),
         'Demo', 'User'
    from dual
   where not exists (select 1 from lib_users
                      where email_address = 'demo@ai-db-insights.dev');
  commit;
end;
/