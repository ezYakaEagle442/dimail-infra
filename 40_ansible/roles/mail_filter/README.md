Antiflood / Bandetect integration
=================================

Summary
-------
- Provides controller-editable whitelists and templates for SMTP/Postfix and Rspamd integration.
- Adds bandetect tasks to append whitelist entries only when necessary, deduplicate entries, and gate `postmap`/reloads with a `CHANGED` flag.

Files and responsibilities
--------------------------
- `roles/smtp_server/files/antiflood_admin/` — admin-editable controller files (senders, ips, auths, rcpts).
- `roles/smtp_server/templates/etc/postfix/*.j2` — rendered whitelist templates deployed to `/etc/postfix/antiflood/`.
- `roles/mail_filter/templates/sender_access.j2` and `roles/mail_filter/tasks/postfix_maps.yml` — integrate whitelist into Postfix `sender_access` maps.
- `roles/smtp_server/tasks/antiflood.yml` and `roles/smtp_server/tasks/bandetect.yml` — Ansible tasks to merge controller files with role defaults and render final whitelists.
- Runtime wrapper `antiflood.sh` (deployed under Postfix role) selects per-criterion whitelist, avoids duplicates, and sets `CHANGED` to trigger `postmap`/reload only when needed.

Design notes
------------
- Controller files are treated as source-of-truth; role defaults provide safe fallbacks.
- Exact-line matching is used to avoid duplicate map entries and to reliably remove blacklisted lines when promoting whitelist entries.
- The `CHANGED` indicator prevents unnecessary `postmap` runs and service reloads.

Testing
-------
- Verify templates render with `ansible-playbook --syntax-check` and by running the role on a staging host.
- On the host, run the `antiflood` detector in dry-run to confirm expected whitelist selection and that `postmap`/reload is only executed when entries are added.

See also
--------
- `roles/smtp_server/files/antiflood_admin/DESIGN.md` for a deeper rationale and alternatives considered.
