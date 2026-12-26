trigger OrderItemTrigger on AgriEdge_OrderItem__c
(after insert, after update) {

    Set<Id> orderIds = new Set<Id>();

    for (AgriEdge_OrderItem__c item : Trigger.new) {
        if (item.AgriEdge_Order__c != null) {
            orderIds.add(item.AgriEdge_Order__c);
        }
    }

    if (!orderIds.isEmpty()) {
        OrderStatusUpdater.updateOrderStatus(orderIds);
        OrderTotalUpdater.updateOrderTotal(orderIds);
    }
}