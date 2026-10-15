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

-- helper approval lifecycle (admin page 27)
delete from lib_email_logs where template_id in (select id from lib_email_templates where system_key in ('HELPER_APPROVED','HELPER_REJECTED'));
delete from lib_email_templates where system_key in ('HELPER_APPROVED','HELPER_REJECTED');
insert into lib_email_templates
  (tenant_id, module, name, subject, body, variables, status, is_system, system_key, locale)
values
  (null, 'AMBULANCE', 'Helper approved',
   'Your helper account is approved',
   '<p>Hi {{helper_name}},</p><p>Your helper account has been <strong>approved</strong>. You now appear in the route planner network - keep your vehicle data and availability up to date.</p>',
   '["helper_name"]', 'active', true, 'HELPER_APPROVED', 'en'),
  (null, 'AMBULANCE', 'Helper rejected',
   'Your helper registration was rejected',
   '<p>Hi {{helper_name}},</p><p>Your helper registration was <strong>rejected</strong>. Contact the dispatch admin if you think this is a mistake.</p>',
   '["helper_name"]', 'active', true, 'HELPER_REJECTED', 'en');

-- transport assignment + status changes
delete from lib_email_logs where template_id in (select id from lib_email_templates where system_key in ('TRANSPORT_ASSIGNED','TRANSPORT_STATUS'));
delete from lib_email_templates where system_key in ('TRANSPORT_ASSIGNED','TRANSPORT_STATUS');
insert into lib_email_templates
  (tenant_id, module, name, subject, body, variables, status, is_system, system_key, locale)
values
  (null, 'AMBULANCE', 'Transport assigned',
   'New transport task: {{animal}} {{from_label}} -> {{to_label}}',
   '<p>Hi {{helper_name}},</p><p>A new transport task was assigned to you:</p>'
   || '<p><strong>{{animal}}</strong><br>From: {{from_label}}<br>To: {{to_label}} ({{km}} km)</p>'
   || '<p>Open the app under <em>My Transports</em> to accept it.</p>',
   '["helper_name","animal","from_label","to_label","km"]', 'active', true, 'TRANSPORT_ASSIGNED', 'en'),
  (null, 'AMBULANCE', 'Transport status changed',
   'Transport of {{animal}} is now {{status}}',
   '<p>The transport <strong>{{animal}}</strong> ({{from_label}} -> {{to_label}}) changed status to <strong>{{status}}</strong>.</p>'
   || '<p>{{notes}}</p>',
   '["animal","from_label","to_label","status","notes"]', 'active', true, 'TRANSPORT_STATUS', 'en');
commit;
/
