role_specific_tags = {
    "sql_master":   [ "sql_server_id" ],
    "imap_front":   [ "imap_sql" ],
    "imap_store":   [ "imap_sql" ],
    "smtp":         [ "smtp_sql" ],
    "mx":           [ "smtp_sql" ],
    "api_server":   [ "api_sql" ],
    "ox":           [ "ox_sql", "ox_name", "ox_store" ],
    "kube":         [ "kube_flavor" ],
    "kube_worker":  [ "control_plane" ],
    "object_store": [ "object_store_flavor" ],
    "idp":          [ "idp_flavor" ],
}

role_specific_lists = {
    "ox":           [ "ox_params" ],
    "backup_sql" :  [ "backup_sql_src" ],
    "backup_mail" : [ "backup_mail_src" ],
    "kubectl":      [ "kubes", "kube_app_names" ],
}
