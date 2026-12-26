public class OrderTotalUpdater {

    public static void updateOrderTotal(Set<Id> orderIds) {

        if (orderIds == null || orderIds.isEmpty()) {
            return;
        }

        Map<Id, Decimal> orderTotals =
            new Map<Id, Decimal>();

        for (AggregateResult ar : [
            SELECT AgriEdge_Order__c orderId,
                   SUM(Total_Price__c) totalAmount
            FROM AgriEdge_OrderItem__c
            WHERE AgriEdge_Order__c IN :orderIds
            GROUP BY AgriEdge_Order__c
        ]) {
            orderTotals.put(
                (Id) ar.get('orderId'),
                (Decimal) ar.get('totalAmount')
            );
        }

        List<AgriEdge_Order__c> ordersToUpdate =
            new List<AgriEdge_Order__c>();

        for (AgriEdge_Order__c ord : [
            SELECT Id, Total_Amount__c, Payment_Status__c
            FROM AgriEdge_Order__c
            WHERE Id IN :orderIds
        ]) {

            Decimal total = orderTotals.containsKey(ord.Id)
                ? orderTotals.get(ord.Id)
                : 0;

            ord.Total_Amount__c = total;
            ord.Payment_Status__c =
                total > 0 ? 'Pending' : 'Paid';

            ordersToUpdate.add(ord);
        }

        if (!ordersToUpdate.isEmpty()) {
            update ordersToUpdate;
        }
    }
}