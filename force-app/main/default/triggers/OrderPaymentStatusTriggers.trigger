trigger OrderPaymentStatusTriggers on AgriEdge_Order__c
(after update) {

    Set<Id> updatedOrderIds = new Set<Id>();

    for (AgriEdge_Order__c ord : Trigger.new) {

        AgriEdge_Order__c oldOrd =
            Trigger.oldMap.get(ord.Id);

        if (
            oldOrd.Payment_Status__c != 'Paid' &&
            ord.Payment_Status__c == 'Paid' &&
            ord.Customer__c != null
        ) {
            updatedOrderIds.add(ord.Id);
        }
    }

    if (!updatedOrderIds.isEmpty()) {
        OrderEmailSender.sendOrderEmail(updatedOrderIds);
    }
}