trigger AgriEdgeOrderTrigger on AgriEdge_Order__c (after insert, after update) {

    if (AgriEdgeOrderTriggerHelper.isTriggerExecuted) {
        return;
    }

    List<AgriEdge_Order__c> relevantOrders =
        new List<AgriEdge_Order__c>();

    for (AgriEdge_Order__c ord : Trigger.new) {

        if (Trigger.isInsert) {
            relevantOrders.add(ord);
        } else {
            AgriEdge_Order__c oldOrd =
                Trigger.oldMap.get(ord.Id);

            if (
                ord.Payment_Status__c != oldOrd.Payment_Status__c ||
                ord.Order_Status__c != oldOrd.Order_Status__c
            ) {
                relevantOrders.add(ord);
            }
        }
    }

    if (!relevantOrders.isEmpty()) {
        AgriEdgeOrderShipmentHelper.processOrderStatusChange(
            relevantOrders
        );
    }
}