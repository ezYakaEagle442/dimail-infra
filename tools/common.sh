ssh_target_for_pf() {
    pf=$1
    if [ "$2" != "" ]; then
      host=$2
    else
      host=main
    fi
    
    case "$pf" in
        ovhprod-old)
            echo ${host}.ox.numerique.gouv.fr
            ;;
        ovhprod)
            echo ${host}.ovhprod.dimail1.numerique.gouv.fr
            ;;
        ovhdev)
            echo ${host}.ovhdev.dimail1.numerique.gouv.fr
            ;;
        osdev2)
            echo ${host}.priv.osdev2.dimail1.numerique.gouv.fr
            ;;
        osprod)
            echo ${host}.priv.osprod.dimail1.numerique.gouv.fr
            ;;
        *)
            echo "JE NE CONNAIS PAS CE '$pf' DONT TU PARLES" 1>&2
            exit 1
            ;;
    esac
}

mariadb_rootpwd_for_pf() {
  pf=$1
  ansible-vault view \
    --vault-password-file ../40_ansible_single/vaultpasswd_file \
    ../40_ansible_single/group_vars/$pf/passwords.yml \
    | grep mysql_root_pwd \
    | sed 's/.*: //'
}

RST="\033[0;0m"
BOLD="\033[1m"
VERT="\033[32m"
ROUGE="\033[31m"
JAUNE="\033[33m"
BLEU="\033[34m"
CYAN="\033[36m"

DEBUG=no

title() {
	MSG="$*"
	FIL=`echo $MSG | sed -e 's/./*/g'`
	MSG="$VERT$MSG$RST$BOLD"
	echo -e $BOLD"*****$FIL*****"$RST
	echo -e $BOLD"**** $MSG ****"$RST
	echo -e $BOLD"*****$FIL*****"$RST
}

step() {
	MSG="$*"
	echo -e $CYAN"** $MSG"$RST
}

ok() {
	MSG="$*"
	echo -e $VERT$MSG$RST
}

ko() {
	MSG="$*"
	echo -e $ROUGE"⚠   $MSG"$RST
}

note() {
    MSG="$*"
    echo -e $JAUNE"🛈   $MSG"$RST
}

debug() {
	MSG="$*"
	if [ "$DEBUG" == "yes" ]; then
		echo "  $MSG"
	fi
}


