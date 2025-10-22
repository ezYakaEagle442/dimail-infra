#!/usr/bin/env nu

export-env {
    plugin use hcl
}

export def roles [inventory: string] {
    open $inventory |
        from hcl |
        get servers |
        transpose server role |
        update role {|v| $v.role.roles} |
        flatten |
        append {server: internet, role: internet}
}

export def servers [inventory: string] {
    open $inventory |
        from hcl |
        get servers |
        columns
}

export def kubes [inventory: string] {
    let servers = open $inventory | from hcl | get servers | transpose server value
    $servers |
    insert kube {|s|
        if "kube" in $s.value.roles { return $s.server }
        if "kube_worker" in $s.value.roles { return $s.value.control_plane }
    } | reject value | flatten | 
    insert kube_flavor {|s| 
        $servers | filter {|k| $k.server == $s.kube}
    } | flatten |
    update kube_flavor {|s|
        $s.kube_flavor.value.kube_flavor
    }
}

export def rules [inventory: string, secgroups: string] {
    let kubes = kubes $inventory
    open $secgroups |
    get locals |
    update mandatory_rules_for_role {|r| $r.mandatory_rules_for_role | format_mandatory_rules_for_roles} |
    update rules_for_all {|r| $r.rules_for_all | format_rules_for_all } |
    update rules_for_kube_flavor {|r| 
        $kubes | insert rules {|k| $r.rules_for_kube_flavor | get $k.kube_flavor} |
        flatten | insert to {|k| $kubes | filter {|s| $s.kube == $k.kube} | get server} | flatten
        | filter {|k| $k.server != $k.to}  
        | select server to name port proto
        | rename server_from server_to name port proto
    }
}

def format_rules_for_all [] {
    update from {|f|
        $f.from |
        split row ":" |
        get 1
    }
}
def format_mandatory_rules_for_roles [] {
    transpose to rule | 
    flatten |
    merge $in.rule |
    reject rule |
    update from {|f|
        if $f.from == "0.0.0.0/0" {
            "internet"
        } else {
            $f.from | split row ":" | get 1
        }
    }
}

export def "matrix" [inventory: string, secgroups: string] {
    let roles = roles $inventory
    let rules = rules $inventory $secgroups
    let mandatory = $rules.mandatory_rules_for_role | 
        insert server_from {|ru|
            $roles |
            filter {|ro|
                $ro.role == $ru.from
            } |
            get server
        } | flatten |
        insert server_to {|ru|
            $roles |
            filter {|ro|
                $ro.role == $ru.to
            } |
            get server
        } | flatten
        | select server_from server_to name port proto
     let all = $rules.rules_for_all |
        insert server_from {|ru|
            $roles |
            filter {|ro|
                $ro.role == $ru.from
            } |
            get server
        } | flatten |
        insert server_to {|ru|
            servers $inventory 
        } | flatten
        | select server_from server_to name port proto
     $mandatory | append $all | append $rules.rules_for_kube_flavor | filter {|r| 
         $r.server_from != $r.server_to
     }
}

export def "to mermaid" [] {
    each {|r|
        $"  ($r.server_from) --($r.port)/($r.proto)--> ($r.server_to)"
    } | prepend ["```mermaid", "flowchart LR"] | append ["```"]| to text
}
