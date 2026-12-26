public class AgriEdgeOrderShipmentHelper {

    public static void processOrderStatusChange(
        List<AgriEdge_Order__c> orders
    ) {
        if (orders == null || orders.isEmpty()) {
            return;
        }

        Set<Id> orderIds = new Set<Id>();

        for (AgriEdge_Order__c ord : orders) {
            if (ord.Id != null) {
                orderIds.add(ord.Id);
            }
        }

        if (orderIds.isEmpty()) {
            return;
        }

        Map<Id, List<AgriEdge_Shipment__c>> shipmentMap =
            new Map<Id, List<AgriEdge_Shipment__c>>();

        for (AgriEdge_Shipment__c ship : [
            SELECT Id, AgriEdge_Order__c, Status__c,
                   Tracking_Number__c
            FROM AgriEdge_Shipment__c
            WHERE AgriEdge_Order__c IN :orderIds
        ]) {
            if (!shipmentMap.containsKey(ship.AgriEdge_Order__c)) {
                shipmentMap.put(
                    ship.AgriEdge_Order__c,
                    new List<AgriEdge_Shipment__c>()
                );
            }

            shipmentMap.get(ship.AgriEdge_Order__c).add(ship);
        }

        List<AgriEdge_OrderItem__c> orderItems = [
            SELECT Id, AgriEdge_Order__c
            FROM AgriEdge_OrderItem__c
            WHERE AgriEdge_Order__c IN :orderIds
        ];

        List<AgriEdge_Order__c> ordersToUpdate =
            new List<AgriEdge_Order__c>();

        List<AgriEdge_Shipment__c> shipmentsToInsert =
            new List<AgriEdge_Shipment__c>();

        List<AgriEdge_Shipment__c> shipmentsToUpdate =
            new List<AgriEdge_Shipment__c>();

        List<AgriEdge_Shipment__c> shipmentsToDelete =
            new List<AgriEdge_Shipment__c>();

        List<AgriEdge_OrderItem__c> itemsToDelete =
            new List<AgriEdge_OrderItem__c>();

        for (AgriEdge_Order__c ord : orders) {

            String newStatus = ord.Order_Status__c;

            if (ord.Payment_Status__c == 'Failed') {
                newStatus = 'Canceled';
            }
            else if (
                (ord.Payment_Status__c == 'Pending' ||
                 ord.Payment_Status__c == 'Paid') &&
                (ord.Order_Status__c == 'New' ||
                 ord.Order_Status__c == 'Canceled')
            ) {
                newStatus = 'Processing';
            }

            if (newStatus != ord.Order_Status__c) {
                ordersToUpdate.add(
                    new AgriEdge_Order__c(
                        Id = ord.Id,
                        Order_Status__c = newStatus
                    )
                );
            }

            if (ord.Payment_Status__c == 'Failed') {

                if (shipmentMap.containsKey(ord.Id)) {
                    shipmentsToDelete.addAll(
                        shipmentMap.get(ord.Id)
                    );
                }

                for (AgriEdge_OrderItem__c item : orderItems) {
                    if (item.AgriEdge_Order__c == ord.Id) {
                        itemsToDelete.add(item);
                    }
                }

                continue;
            }

            if (
                newStatus == 'Processing' &&
                !shipmentMap.containsKey(ord.Id)
            ) {
                shipmentsToInsert.add(
                    new AgriEdge_Shipment__c(
                        AgriEdge_Order__c = ord.Id,
                        Tracking_Number__c =
                            'T' + String.valueOf(ord.Id).right(14),
                        Status__c = 'Pending'
                    )
                );
            }

            if (shipmentMap.containsKey(ord.Id)) {
                for (AgriEdge_Shipment__c ship :
                     shipmentMap.get(ord.Id)) {

                    if (newStatus == 'Shipped') {
                        if (ship.Status__c != 'In Transit') {
                            ship.Status__c = 'In Transit';
                            shipmentsToUpdate.add(ship);
                        }
                    }
                    else if (newStatus == 'Delivered') {
                        if (ship.Status__c != 'Delivered') {
                            ship.Status__c = 'Delivered';
                            shipmentsToUpdate.add(ship);
                        }
                    }
                }
            }
        }

        Boolean previousFlag =
            AgriEdgeOrderTriggerHelper.isTriggerExecuted;

        AgriEdgeOrderTriggerHelper.isTriggerExecuted = true;

        try {
            if (!shipmentsToInsert.isEmpty()) {
                insert shipmentsToInsert;
            }

            if (!ordersToUpdate.isEmpty()) {
                update ordersToUpdate;
            }

            if (!shipmentsToUpdate.isEmpty()) {
                update shipmentsToUpdate;
            }

            if (!shipmentsToDelete.isEmpty()) {
                delete shipmentsToDelete;
            }

            if (!itemsToDelete.isEmpty()) {
                delete itemsToDelete;
            }

        } finally {
            AgriEdgeOrderTriggerHelper.isTriggerExecuted =
                previousFlag;
        }
    }


    // Shipment status to Order status synchronization.

    @InvocableMethod(
        label='Update Order Status From Shipment'
    )
    public static void updateOrderStatusFromShipments(
        List<AgriEdge_Shipment__c> shipments
    ) {
        if (shipments == null || shipments.isEmpty()) {
            return;
        }

        Map<Id, String> orderStatusMap =
            new Map<Id, String>();

        for (AgriEdge_Shipment__c ship : shipments) {

            if (ship.AgriEdge_Order__c == null) {
                continue;
            }

            if (ship.Status__c == 'Delivered') {
                orderStatusMap.put(
                    ship.AgriEdge_Order__c,
                    'Delivered'
                );
            }
            else if (
                ship.Status__c == 'In Transit' &&
                !orderStatusMap.containsKey(
                    ship.AgriEdge_Order__c
                )
            ) {
                orderStatusMap.put(
                    ship.AgriEdge_Order__c,
                    'Shipped'
                );
            }
        }

        if (orderStatusMap.isEmpty()) {
            return;
        }

        List<AgriEdge_Order__c> ordersToUpdate =
            new List<AgriEdge_Order__c>();

        for (AgriEdge_Order__c ord : [
            SELECT Id, Order_Status__c
            FROM AgriEdge_Order__c
            WHERE Id IN :orderStatusMap.keySet()
        ]) {

            String newStatus = orderStatusMap.get(ord.Id);

            if (ord.Order_Status__c != newStatus) {
                ordersToUpdate.add(
                    new AgriEdge_Order__c(
                        Id = ord.Id,
                        Order_Status__c = newStatus
                    )
                );
            }
        }

        if (!ordersToUpdate.isEmpty()) {

            Boolean previousFlag =
                AgriEdgeOrderTriggerHelper.isTriggerExecuted;

            AgriEdgeOrderTriggerHelper.isTriggerExecuted = true;

            try {
                update ordersToUpdate;
            } finally {
                AgriEdgeOrderTriggerHelper.isTriggerExecuted =
                    previousFlag;
            }
        }
    }
}