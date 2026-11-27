# SPDX-License-Identifier: Apache-2.0
# Applied only to the verified open62541 1.5.10 source in an owned build workspace.
# Keep upstream MPL-2.0 notices, export the received Session revision through
# the existing connection-attribute API and add dormant counters used only by
# the separately built secure test peer.
if(NOT IS_ABSOLUTE "${WOTEX_SDK_SOURCE}")
  message(FATAL_ERROR "An explicit absolute SDK source directory is required")
endif()

set(files src/client/ua_client_internal.h src/client/ua_client_connect.c src/client/ua_client.c
  src/server/ua_server_internal.h src/server/ua_subscription.c
  src/server/ua_services_subscription.c src/ua_types_encoding_binary.c)
set(expected
  dc5e01513f452080e7e50430cfdbb679b88a4c19116a74aceed56c92c8b234b7
  b2753bd28bd449fd2414d012a7bf1944db2df43265d8490cdbafe1e1eb7189ab
  f55b0e6d712888eaae9c123b7ba542e0435ca97c826bcefeb12b9349cca94099
  2847701a1db3554ec0dfda307a178e3c3de7c18c18e447d53c62c7f1a5edd67c
  cf4948b01f6fe49b6041953dd096e644c696b2c62e18863589b59c09e493b158
  e9065777be0e2d33b0ecb0c6e0f19b20899b7701c2385f88ebfd8081f836d96f
  fc5315403cb6884599e3c621b6ea8cf072b4a8da17b7f964a7e60812299729a9)
foreach(index RANGE 0 6)
  list(GET files ${index} name)
  list(GET expected ${index} digest)
  set(path "${WOTEX_SDK_SOURCE}/${name}")
  if(NOT EXISTS "${path}" OR IS_DIRECTORY "${path}" OR IS_SYMLINK "${path}")
    message(FATAL_ERROR "Missing or nonregular reviewed SDK input")
  endif()
  file(SHA256 "${path}" actual)
  if(NOT actual STREQUAL digest)
    message(FATAL_ERROR "Reviewed SDK input digest mismatch")
  endif()
  file(READ "${path}" source_${index})
endforeach()

string(REPLACE "    UA_SessionState sessionState;"
  "    UA_SessionState sessionState;\n    UA_Double revisedSessionTimeout; /* WOP: preserve the server revision */"
  source_0 "${source_0}")
string(REPLACE "    /* Activate the new Session */\n    client->sessionState = UA_SESSIONSTATE_CREATED;"
  "    /* Preserve the server value without replacing it with the request. */\n    client->revisedSessionTimeout = csr->revisedSessionTimeout;\n\n    /* Activate the new Session */\n    client->sessionState = UA_SESSIONSTATE_CREATED;"
  source_1 "${source_1}")
string(REPLACE "    client->requestHandle = 0;"
  "    client->requestHandle = 0;\n    client->revisedSessionTimeout = 0;"
  source_1 "${source_1}")
# A caller-pinned secure endpoint starts its first channel using its exact
# certificate/policy/mode. Discover the real endpoint/token policy over that
# channel, without a None-channel FindServers hop or URL substitution.
string(REPLACE
  "    if(client->discoveryUrl.length == 0) {\n        setConnectStatus(client, requestFindServers(client));\n        return;\n    }"
  "    if(client->discoveryUrl.length == 0) {\n        if(client->config.endpoint.serverCertificate.length > 0) {\n            UA_StatusCode copied = UA_String_copy(&client->config.endpointUrl,\n                                                  &client->discoveryUrl);\n            if(copied != UA_STATUSCODE_GOOD) {\n                setConnectStatus(client, copied);\n                return;\n            }\n        } else {\n            setConnectStatus(client, requestFindServers(client));\n            return;\n        }\n    }"
  source_1 "${source_1}")
string(REPLACE
  "    if(endpointUnconfigured(&client->endpoint)) {\n        setConnectStatus(client, requestGetEndpoints(client));"
  "    if(endpointUnconfigured(&client->endpoint) ||\n       (client->config.endpoint.serverCertificate.length > 0 &&\n        client->endpoint.userIdentityTokensSize == 0)) {\n        setConnectStatus(client, requestGetEndpoints(client));"
  source_1 "${source_1}")
string(REPLACE
  "    /* Matching ApplicationUri if defined */\n    if(client->config.applicationUri.length > 0 &&"
  "    /* A pinned secure caller never follows a server-supplied URL or leaf. */\n    if(client->config.endpoint.serverCertificate.length > 0 &&\n       (!UA_String_equal(&client->config.endpointUrl, &endpoint->endpointUrl) ||\n        client->config.certificateVerification.verifyCertificate(\n            &client->config.certificateVerification,\n            &endpoint->serverCertificate) != UA_STATUSCODE_GOOD))\n        return false;\n\n    /* Matching ApplicationUri if defined */\n    if(client->config.applicationUri.length > 0 &&"
  source_1 "${source_1}")
string(REPLACE
  "    /* Return the first UserTokenPolicy matching the config */\n    for(size_t j = 0; j < endpoint->userIdentityTokensSize; ++j) {"
  "    /* Ambiguous token selection fails before CreateSession. */\n    UA_UserTokenPolicy *selectedTokenPolicy = NULL;\n    for(size_t j = 0; j < endpoint->userIdentityTokensSize; ++j) {"
  source_1 "${source_1}")
string(REPLACE
  "        if(matchUserTokenPolicy(client, endpoint, tokenPolicy, logPrefix))\n            return tokenPolicy;\n    }\n\n    return NULL;"
  "        if(matchUserTokenPolicy(client, endpoint, tokenPolicy, logPrefix)) {\n            if(selectedTokenPolicy) return NULL;\n            selectedTokenPolicy = tokenPolicy;\n        }\n    }\n\n    return selectedTokenPolicy;"
  source_1 "${source_1}")
string(REPLACE "#define UA_CONNECTIONATTRIBUTESSIZE 3" "#define UA_CONNECTIONATTRIBUTESSIZE 4"
  source_2 "${source_2}")
string(REPLACE "    {0, UA_STRING_STATIC(\"securityMode\")}"
  "    {0, UA_STRING_STATIC(\"securityMode\")},\n    {0, UA_STRING_STATIC(\"revisedSessionTimeout\")}"
  source_2 "${source_2}")
string(REPLACE
  "                             &UA_TYPES[UA_TYPES_MESSAGESECURITYMODE]);\n    } else {"
  "                             &UA_TYPES[UA_TYPES_MESSAGESECURITYMODE]);\n    } else if(UA_QualifiedName_equal(&key, &connectionAttributes[3])) {\n        if(client->sessionState != UA_SESSIONSTATE_ACTIVATED)\n            return UA_STATUSCODE_BADNOTCONNECTED;\n        UA_Variant_setScalar(&localAttr, &client->revisedSessionTimeout,\n                             &UA_TYPES[UA_TYPES_DOUBLE]);\n    } else {"
  source_2 "${source_2}")

# The peer arms these fields through in-protocol methods. They remain zero for
# every production server and do not change client or wire behavior unless a
# dedicated test peer explicitly sets them.
string(REPLACE
  "    UA_UInt32 lastSubscriptionId; /* To generate unique SubscriptionIds */"
  "    UA_UInt32 lastSubscriptionId; /* To generate unique SubscriptionIds */\n\n    /* WOP test-peer-only deterministic service faults. */\n    UA_UInt32 wotexPeerWithhold;\n    UA_Boolean wotexPeerDiscard;\n    UA_UInt32 wotexPeerWithheld;\n    UA_UInt32 wotexPeerRepublished;\n    UA_UInt32 wotexPeerFailDeletes;\n    UA_UInt32 wotexPeerFailAcks;"
  source_3 "${source_3}")
string(REPLACE
  "        sub->nextSequenceNumber =\n            UA_Subscription_nextSequenceNumber(sub->nextSequenceNumber);\n    }\n\n    /* Get the available sequence numbers from the retransmission queue */"
  "        sub->nextSequenceNumber =\n            UA_Subscription_nextSequenceNumber(sub->nextSequenceNumber);\n\n        /* A test peer can retain this notification for Republish while sending\n         * a keepalive at the next sequence number. */\n        if(server->wotexPeerWithhold > 0) {\n            --server->wotexPeerWithhold;\n            ++server->wotexPeerWithheld;\n            UA_UInt32 withheldSequence = message->sequenceNumber;\n            UA_NotificationMessage_init(message);\n            if(server->wotexPeerDiscard && retransmission) {\n                UA_Subscription_removeRetransmissionMessage(sub, withheldSequence);\n                retransmission = NULL;\n            }\n            message->publishTime = el->dateTime_now(el);\n            message->sequenceNumber = sub->nextSequenceNumber;\n            notifications = 0;\n        }\n    }\n\n    /* Get the available sequence numbers from the retransmission queue */"
  source_4 "${source_4}")
string(REPLACE
  "    /* Set the maxTime if a timeout hint is defined */"
  "    if(server->wotexPeerFailAcks > 0 && entry_response->resultsSize > 0) {\n        --server->wotexPeerFailAcks;\n        for(size_t i = 0; i < entry_response->resultsSize; i++)\n            entry_response->results[i] = UA_STATUSCODE_BADINTERNALERROR;\n    }\n\n    /* Set the maxTime if a timeout hint is defined */"
  source_5 "${source_5}")
string(REPLACE
  "    /* Notify the application */\n    notifySubscription(server, sub,\n                       UA_APPLICATIONNOTIFICATIONTYPE_SUBSCRIPTION_DELETED);"
  "    if(server->wotexPeerFailDeletes > 0) {\n        --server->wotexPeerFailDeletes;\n        *result = UA_STATUSCODE_BADINTERNALERROR;\n        return;\n    }\n\n    /* Notify the application */\n    notifySubscription(server, sub,\n                       UA_APPLICATIONNOTIFICATIONTYPE_SUBSCRIPTION_DELETED);"
  source_5 "${source_5}")
string(REPLACE
  "    /* Reset the lifetime counter */\n    Subscription_resetLifetime(sub);\n\n    /* Update the subscription statistics */\n#ifdef UA_ENABLE_DIAGNOSTICS\n    sub->republishRequestCount++;"
  "    ++server->wotexPeerRepublished;\n\n    /* Reset the lifetime counter */\n    Subscription_resetLifetime(sub);\n\n    /* Update the subscription statistics */\n#ifdef UA_ENABLE_DIAGNOSTICS\n    sub->republishRequestCount++;"
  source_5 "${source_5}")

# QualifiedName fields carry wire indexes. Keep the 1.5.7 binary behavior so
# the newer SDK cannot project an out-of-table name onto a different index.
# The NodeId and ExpandedNodeId namespace mapping still runs.
string(REPLACE
  "    UA_UInt16 nsIndex = src->namespaceIndex;\n    if(ctx->opts.namespaceMapping)\n        nsIndex = UA_NamespaceMapping_local2Remote(ctx->opts.namespaceMapping, nsIndex);\n    status ret = ENCODE_DIRECT(&nsIndex, UInt16);"
  "    status ret = ENCODE_DIRECT(&src->namespaceIndex, UInt16);"
  source_6 "${source_6}")
string(REPLACE
  "    status ret = DECODE_DIRECT(&dst->namespaceIndex, UInt16);\n    if(ctx->opts.namespaceMapping)\n        dst->namespaceIndex = UA_NamespaceMapping_remote2Local(\n            ctx->opts.namespaceMapping, dst->namespaceIndex);"
  "    status ret = DECODE_DIRECT(&dst->namespaceIndex, UInt16);"
  source_6 "${source_6}")

# Every input has been checked before any source is changed. Failed builds never
# get a completion receipt; build reuse verifies every patched artifact.
set(patched
  517f1d7c70e92716d99b88b5c9bd37269ad1256897934b053a5f376d4864e9d1
  976e4570e928d054f7b9d4cc7fdd4674709b03b81c011cc4bf707acc1ad29d44
  67c57cb5bc79b7f0af88818912e70cc50c8729a395939cf76d31b41f6757fd01
  626d3007584f8770ff5685763822ce78595257e55146ba28ec4f53c00cd4c2ec
  e8491a7a0f4c109e6e26c1f6947a7f3e2a00e13d6e8e8a239f9d57719a78dee1
  f4d6a0d2b2b4f5bc4097557c6523cba30fc4b8572ea18263d0b79a46f4039550
  929549fbdf1813e14d5cff36ae67af6e77a353e6cca8d9f34a5a5b7b24ec68d3)
foreach(index RANGE 0 6)
  list(GET patched ${index} expected_output)
  string(SHA256 actual_output "${source_${index}}")
  if(NOT actual_output STREQUAL expected_output)
    message(FATAL_ERROR "Reviewed SDK patch output mismatch")
  endif()
endforeach()
foreach(index RANGE 0 6)
  list(GET files ${index} name)
  file(WRITE "${WOTEX_SDK_SOURCE}/${name}" "${source_${index}}")
  string(SHA256 digest "${source_${index}}")
  message(STATUS "Reviewed SDK patch: ${name} ${digest}")
endforeach()
