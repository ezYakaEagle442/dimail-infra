#!/bin/bash

function refresh_token {
	TOKEN=$(http --form POST ${KEYCLOAK_URL}/realms/master/protocol/openid-connect/token \
		client_id=admin-cli grant_type=password \
		username=${ADMIN_USER} password=${ADMIN_PASSWORD} |
		jq -r '.access_token')
}

function create_clients() {
	for client in $(find ${DATA}/ -maxdepth 1 -name "client-${1}-*.json"); do
		refresh_token
		CLIENT_ID=$(jq -r '.clientId' ${client})
		if http -A bearer -a ${TOKEN} GET ${KEYCLOAK_URL}/admin/realms/${1}/clients | jq -e --arg client_id ${CLIENT_ID} '.[] | select(.clientId == $client_id)' &>/dev/null; then
			echo "Client ${CLIENT_ID} update client"
			ID=$(http -A bearer -a ${TOKEN} GET ${KEYCLOAK_URL}/admin/realms/${1}/clients | jq -r --arg client_id ${CLIENT_ID} '.[] | select (.clientId == $client_id) | .id')
			http -A bearer -a ${TOKEN} PUT ${KEYCLOAK_URL}/admin/realms/${1}/clients/${ID} <${client}
		else
			echo "Create client ${CLIENT_ID}"
			http -A bearer -a ${TOKEN} POST ${KEYCLOAK_URL}/admin/realms/${1}/clients <${client}
		fi
	done
}

function create_idp() {
	for idp in $(find ${DATA}/ -maxdepth 1 -name "identity-${1}-*.json"); do
		refresh_token
		IDP_ALIAS=$(jq -r '.alias' ${idp})
		if http -A bearer -a ${TOKEN} GET ${KEYCLOAK_URL}/admin/realms | jq -e --arg alias ${IDP_ALIAS} --arg realm_name ${REALM_NAME} '.[] | select(.realm == $realm_name) | .identityProviders | .[] | select(.alias == $alias)' &>/dev/null; then
			echo "Idp ${IDP_ALIAS} update"
			http -A bearer -a ${TOKEN} PUT ${KEYCLOAK_URL}/admin/realms/${1}//identity-provider/instances/${IDP_ALIAS} <${idp}
		else
			echo "Create idp ${IDP_ALIAS}"
			http -A bearer -a ${TOKEN} POST ${KEYCLOAK_URL}/admin/realms/${1}/identity-provider/instances <${idp}
		fi
	done
}

refresh_token
for realm in $(find ${DATA}/ -maxdepth 1 -name "realm-*.json"); do
	REALM_NAME=$(jq -r '.realm' ${realm})
	if http -A bearer -a ${TOKEN} GET ${KEYCLOAK_URL}/admin/realms | jq -e --arg realm_name ${REALM_NAME} '.[] | select(.realm == $realm_name)' &>/dev/null; then
		echo "Realm ${REALM_NAME} already present"
		create_clients ${REALM_NAME}
		create_idp ${REALM_NAME}
	else
		echo "Create realm ${REALM_NAME}"
		http -A bearer -a ${TOKEN} POST ${KEYCLOAK_URL}/admin/realms <${realm}
		create_clients ${REALM_NAME}
		create_idp ${REALM_NAME}
	fi
done
