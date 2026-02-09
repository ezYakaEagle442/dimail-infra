Antiflood / Bandetect Design
=============================

Overview
--------
This document explains the runtime and controller integration for the antiflood / bandetect features delivered by the SMTP role.

Key goals
---------
- Allow administrators to edit whitelists from the controller (git-backed) rather than editing host files directly.
- Provide per-criterion whitelists (senders, recipient patterns, authenticated identities, and IPs).
- Ensure the runtime detector/wrapper only changes maps and reloads services when strictly necessary (avoid flapping and expensive reloads).
- Keep the Ansible role flexible: controller files are the source-of-truth but role defaults provide sane fallbacks.

Runtime behaviour
-----------------
- The detector (bandetect/antiflood) produces candidate entries; the wrapper (`antiflood.sh`) captures detector output and an identifying header (comment) which indicates which per-criterion whitelist to consult.
- The wrapper checks the appropriate controller-provided whitelist file for an exact-line match; if missing, it appends the canonical line and marks a `CHANGED` flag.
- After processing all candidates, the wrapper will run `postmap` (for Postfix maps) and reload Postfix or restart Rspamd only if `CHANGED` is set.
- Exact-line comparisons are used for idempotence: identical lines are not duplicated and are easy to remove/migrate.

Ansible/controller integration
------------------------------
- Controller files live under the role at `roles/smtp_server/files/antiflood_admin/` and are intended for administrator edits via the configuration repository.
- Ansible tasks merge controller files with role defaults (variables in `defaults/main.yml`) to compute `final_antiflood_whitelist_*` lists. Merge steps normalize and deduplicate entries.
- Templates under `roles/smtp_server/templates/etc/postfix/` render the final whitelist maps and are deployed to `/etc/postfix/antiflood/` on hosts. Post-deploy tasks remove corresponding blacklist lines from Rspamd and Postfix maps where relevant.

Feature toggles added to dimail-infra-template
---------------------------------------------
Two boolean feature toggles were added to the dimail-infra-template to control deployment and behaviour. Set these in your template defaults or in group/host vars to enable or disable the features.

- `smtp_antiflood_bandetect`: enable the bandetect runtime integration and Ansible tasks for automatic detection and whitelisting. Type: boolean. Default: false.
- `smtp_antiflood_admin_whitelists`: enable controller-managed admin whitelists (use files under `roles/smtp_server/files/antiflood_admin/` and render templates). Type: boolean. Default: false.

Examples
--------
Enable both features via group vars (example `group_vars/smtp/main.yml`):

```yaml
smtp_antiflood_bandetect: true
smtp_antiflood_admin_whitelists: true
```

Operational notes
-----------------
- When enabling admin whitelists, ensure administrators know the canonical line format used by the runtime wrapper; differing whitespace or ordering will prevent deduplication/removal.
- The `CHANGED` gating reduces unnecessary `postmap` and service reloads — however, during rollout you may temporarily enable more verbose logging to verify correct behaviour.

Alternatives considered
-----------------------
- Using a key/value database for maps (e.g., Redis) was considered but rejected for simplicity and to keep Postfix/Rspamd maps editable via standard configuration files and `postmap`.
- Allowing fuzzy matching / regex-based removal of blacklist entries was considered but rejected in favour of exact-line matching to avoid accidental mass-removals.

Where to look in the repository
------------------------------
- `roles/smtp_server/tasks/antiflood.yml` — role tasks for whitelist merging and template rendering.
- `roles/smtp_server/tasks/bandetect.yml` — bandetect integration tasks.
- `roles/mail_filter/tasks/postfix_maps.yml` — maps integration into Postfix `sender_access`.
- `roles/smtp_server/files/antiflood_admin/` — example controller-editable files.
