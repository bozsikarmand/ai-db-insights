-- System email templates the LIB MFA flow relies on (upstream seeds these in
-- the homelab provisioning; the local demo stack ships them with the app).
-- Placeholders use the lib_email_pkg render syntax: {{variable}} escaped,
-- {{raw_variable}} unescaped.
delete from lib_email_logs where template_id in (
  select id from lib_email_templates where system_key = 'MFA_EMAIL');

delete from lib_email_templates where system_key = 'MFA_EMAIL';

insert into lib_email_templates
  (tenant_id, module, name, subject, body, variables, status, is_system, system_key, locale)
values
  (null, 'MFA', 'MFA verification code',
   'Your AI Database Insights sign-in code',
   '<p>Your verification code:</p>'
   || '<p style="font-size:24px;letter-spacing:4px;"><strong>{{short_code}}</strong></p>'
   || '<p>Valid for {{expiry_minutes}} minutes. Alternatively open: {{raw_url}}</p>'
   || '<p>If you did not request this, ignore this email.</p>',
   '["short_code","url","expiry_minutes","token"]', 'active', true, 'MFA_EMAIL', 'en');
commit;
/
