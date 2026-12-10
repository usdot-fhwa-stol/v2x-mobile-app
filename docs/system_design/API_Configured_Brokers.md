
# API Configured MQTT Behavior
With the introduction of the V3 API, the V2X-Mobile-App is gradually moving to a model where more configuration is performed by the back-end APIs as opposed to stored within the application itself. The purpose of this is to allow greater flexibility and control by V2X administrators of how mobile devices are interacting with V2X services. In particular, these changes give the team the ability to change topics, structures and deployments quickly before major demonstrations without needing to create a full new revision of the V2X-Mobile-App.

Full design documentation on the new Providers API is available [here](https://github.com/usdot-fhwa-stol/v2x-app-api/blob/docs/mqtt-provider-runbook/docs/design/mqtt-providers.md)

## MQTT Providers API
One of the key additions to the V3 API is the addition of the providers endpoints. These endpoints allow the V2X-Mobile-App to download information on MQTT brokers directly rather than hard-coding broker behavior into the application. This allows for app behavior to be quickly updated without needing to perform new releases of the mobile application. 

With the addition of the providers API. The new workflow for connecting to MQTT brokers is as follows

1. Get a list of Active Providers from the Partner API
2. Retrieve MQTT broker credentials for each provider
3. Download ACL rules and topics lists for each provider
4. Connect to the Provider using the supplied credentials
5. Subscribe to topics based upon ACL rules downloaded from the provider

## REST Proxy
In addition to providing data on MQTT brokers to connect to. The providers API can also be used to proxy REST requests from the Mobile application to remote APIs. This offers numerous advantages over having the mobile app interface directly with 3rd party API's including:
1. Prevents sharing 3rd party API credentials directly with mobile apps
2. Ensure numerous V2X-Mobile-App instances don't overwhelm 3rd party APIs 
3. Allow caching by the partner API for data pulled from 3rd party API's
4. Allow partner API to configure how the V2X-Mobile-App interacts with 3rd party API's without requiring App updates
5. Simplify deployment and whitelist requirements for closed network V2X-Mobile-App implementations

Currently, the AV broker is schedule as the first implementation that leverages this new approach and API. Since there are no other data sources that currently leverage this structure, no migration is anticipated.


## Implementation Plan
As of December, 2026 - The V2X-Mobile-App will begin to use the providers API for all new broker additions (AV broker). 
Existing brokers (NMI / ETX) will continue to use the V2 API endpoints for registration and credentials until the V3 API endpoints are fully tested. After this they should be migrated to the new V3 API as development time allows.