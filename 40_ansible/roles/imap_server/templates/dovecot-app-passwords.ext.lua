-- local driver = require "luasql.mysql"
local DBI = require('DBI')

function auth_password_verify(req, password)
  dovecot.i_info(password)

  select_passwords:execute(req.username, req.domain)

  for row in select_passwords:rows(true) do
     dovecot.i_info(row.password)
     if req:password_verify(row.password, password) > 0 then
       dovecot.i_info("welcome with love from SQL")
       return dovecot.auth.PASSDB_RESULT_OK, "password=pass"
     end  
  end

  return dovecot.auth.PASSDB_RESULT_USER_UNKNOWN, "no such user"
end

function script_init()
  dovecot.i_info("je passe par là")
  dbh = assert(DBI.Connect('MySQL', '{{ openxchange_db }}', '{{ openxchange_user }}', '{{ openxchange_password }}'))
  select_passwords = assert(dbh:prepare("SELECT password from users where username = ? and domain = ?"))
  return 0
end

function script_deinit()
  select_passwords:close()
  dbh:close()
end
