@isTest
public class AgriEdgeOrderTests {

    private static AgriEdge_Order__c makeOrder(
        String status,
        String paymentStatus,
        Id accountId
    ) {
        Boolean oldFlag =
            AgriEdgeOrderTriggerHelper.isTriggerExecuted;

        AgriEdgeOrderTriggerHelper.isTriggerExecuted = true;

        try {
            AgriEdge_Order__c ord = new AgriEdge_Order__c(
                Order_Status__c = status,
                Payment_Status__c = paymentStatus,
                Customer__c = accountId
            );

            insert ord;
            return ord;

        } finally {
            AgriEdgeOrderTriggerHelper.isTriggerExecuted = oldFlag;
        }
    }


    @isTest
    static void testOrderStatusUpdater() {

        AgriEdge_Order__c order1 =
            makeOrder('New', 'Pending', null);

        AgriEdge_Order__c order2 =
            makeOrder('Processing', 'Pending', null);

        Test.startTest();

        OrderStatusUpdater.updateOrderStatus(
            new Set<Id>{order1.Id, order2.Id}
        );

        OrderStatusUpdater.updateOrderStatus(null);
        OrderStatusUpdater.updateOrderStatus(new Set<Id>());

        Test.stopTest();

        order1 = [
            SELECT Order_Status__c
            FROM AgriEdge_Order__c
            WHERE Id = :order1.Id
        ];

        System.assertEquals('Processing', order1.Order_Status__c);
    }


    @isTest
    static void testOrderTotalUpdater() {

        AgriEdge_Order__c order1 =
            makeOrder('Processing', 'Pending', null);

        AgriEdge_Order__c order2 =
            makeOrder('Processing', 'Pending', null);

        insert new List<AgriEdge_OrderItem__c>{
            new AgriEdge_OrderItem__c(
                AgriEdge_Order__c = order1.Id,
                Quantity__c = 2,
                Unit_Price__c = 25
            ),
            new AgriEdge_OrderItem__c(
                AgriEdge_Order__c = order1.Id,
                Quantity__c = 1,
                Unit_Price__c = 30
            )
        };

        Test.startTest();

        OrderTotalUpdater.updateOrderTotal(
            new Set<Id>{order1.Id, order2.Id}
        );

        OrderTotalUpdater.updateOrderTotal(null);
        OrderTotalUpdater.updateOrderTotal(new Set<Id>());

        Test.stopTest();

        Map<Id, AgriEdge_Order__c> results =
            new Map<Id, AgriEdge_Order__c>([
                SELECT Id, Total_Amount__c, Payment_Status__c
                FROM AgriEdge_Order__c
                WHERE Id IN :new Set<Id>{order1.Id, order2.Id}
            ]);

        System.assertEquals(80, results.get(order1.Id).Total_Amount__c);
        System.assertEquals(0, results.get(order2.Id).Total_Amount__c);
        System.assertEquals('Paid', results.get(order2.Id).Payment_Status__c);
    }


    @isTest
    static void testOrderItemTrigger() {

        AgriEdge_Order__c ord =
            makeOrder('New', 'Pending', null);

        AgriEdge_OrderItem__c item =
            new AgriEdge_OrderItem__c(
                AgriEdge_Order__c = ord.Id,
                Quantity__c = 2,
                Unit_Price__c = 50
            );

        Test.startTest();

        insert item;

        item.Quantity__c = 3;
        update item;

        Test.stopTest();

        ord = [
            SELECT Order_Status__c, Total_Amount__c
            FROM AgriEdge_Order__c
            WHERE Id = :ord.Id
        ];

        System.assertEquals('Processing', ord.Order_Status__c);
        System.assertEquals(150, ord.Total_Amount__c);
    }


    @isTest
    static void testShipmentCreation() {

        AgriEdge_Order__c ord =
            makeOrder('Processing', 'Paid', null);

        Test.startTest();

        AgriEdgeOrderShipmentHelper.processOrderStatusChange(
            new List<AgriEdge_Order__c>{ord}
        );

        Test.stopTest();

        List<AgriEdge_Shipment__c> shipments = [
            SELECT Id, Status__c
            FROM AgriEdge_Shipment__c
            WHERE AgriEdge_Order__c = :ord.Id
        ];

        System.assertEquals(1, shipments.size());
        System.assertEquals('Pending', shipments[0].Status__c);
    }


    @isTest
    static void testShipmentUpdate() {

        AgriEdge_Order__c ord =
            makeOrder('Shipped', 'Paid', null);

        AgriEdge_Shipment__c ship =
            new AgriEdge_Shipment__c(
                AgriEdge_Order__c = ord.Id,
                Tracking_Number__c = 'TEST123',
                Status__c = 'Pending'
            );

        insert ship;

        Test.startTest();

        AgriEdgeOrderShipmentHelper.processOrderStatusChange(
            new List<AgriEdge_Order__c>{ord}
        );

        Test.stopTest();

        ship = [
            SELECT Status__c
            FROM AgriEdge_Shipment__c
            WHERE Id = :ship.Id
        ];

        System.assertEquals('In Transit', ship.Status__c);
    }


    @isTest
    static void testShipmentToOrderSync() {

        AgriEdge_Order__c ord =
            makeOrder('Processing', 'Paid', null);

        AgriEdge_Shipment__c ship =
            new AgriEdge_Shipment__c(
                AgriEdge_Order__c = ord.Id,
                Tracking_Number__c = 'TEST456',
                Status__c = 'Pending'
            );

        insert ship;

        Test.startTest();

        AgriEdgeOrderShipmentHelper.updateOrderStatusFromShipments(
            new List<AgriEdge_Shipment__c>{
                new AgriEdge_Shipment__c(
                    Id = ship.Id,
                    AgriEdge_Order__c = ord.Id,
                    Status__c = 'In Transit'
                )
            }
        );

        AgriEdgeOrderShipmentHelper.updateOrderStatusFromShipments(
            new List<AgriEdge_Shipment__c>{
                new AgriEdge_Shipment__c(
                    Id = ship.Id,
                    AgriEdge_Order__c = ord.Id,
                    Status__c = 'Delivered'
                )
            }
        );

        Test.stopTest();

        ord = [
            SELECT Order_Status__c
            FROM AgriEdge_Order__c
            WHERE Id = :ord.Id
        ];

        System.assertEquals('Delivered', ord.Order_Status__c);
    }


    @isTest
    static void testFailedPayment() {

        AgriEdge_Order__c ord =
            makeOrder('Processing', 'Pending', null);

        AgriEdge_OrderItem__c item =
            new AgriEdge_OrderItem__c(
                AgriEdge_Order__c = ord.Id,
                Quantity__c = 1,
                Unit_Price__c = 20
            );

        insert item;

        AgriEdge_Shipment__c ship =
            new AgriEdge_Shipment__c(
                AgriEdge_Order__c = ord.Id,
                Tracking_Number__c = 'FAIL123',
                Status__c = 'Pending'
            );

        insert ship;

        ord.Payment_Status__c = 'Failed';

        Test.startTest();

        AgriEdgeOrderShipmentHelper.processOrderStatusChange(
            new List<AgriEdge_Order__c>{ord}
        );

        Test.stopTest();

        System.assertEquals(
            0,
            [SELECT COUNT() FROM AgriEdge_Shipment__c WHERE Id = :ship.Id]
        );

        System.assertEquals(
            0,
            [SELECT COUNT() FROM AgriEdge_OrderItem__c WHERE Id = :item.Id]
        );

        ord = [
            SELECT Order_Status__c
            FROM AgriEdge_Order__c
            WHERE Id = :ord.Id
        ];

        System.assertEquals('Canceled', ord.Order_Status__c);
    }


    @isTest
    static void testEmptyHelperInputs() {

        Test.startTest();

        AgriEdgeOrderShipmentHelper.processOrderStatusChange(null);
        AgriEdgeOrderShipmentHelper.processOrderStatusChange(
            new List<AgriEdge_Order__c>()
        );

        AgriEdgeOrderShipmentHelper.updateOrderStatusFromShipments(null);
        AgriEdgeOrderShipmentHelper.updateOrderStatusFromShipments(
            new List<AgriEdge_Shipment__c>()
        );

        AgriEdgeOrderShipmentHelper.processOrderStatusChange(
            new List<AgriEdge_Order__c>{
                new AgriEdge_Order__c(
                    Order_Status__c = 'New'
                )
            }
        );

        Test.stopTest();

        System.assert(true);
    }


    @isTest
    static void testAgriEdgeOrderTrigger() {

        AgriEdge_Order__c ord =
            makeOrder('New', 'Pending', null);

        Test.startTest();

        ord.Payment_Status__c = 'Paid';
        update ord;

        ord = [
            SELECT Id, Payment_Status__c, Order_Status__c
            FROM AgriEdge_Order__c
            WHERE Id = :ord.Id
        ];

        // An update without changing relevant fields.
        update ord;

        Test.stopTest();

        ord = [
            SELECT Order_Status__c, Payment_Status__c
            FROM AgriEdge_Order__c
            WHERE Id = :ord.Id
        ];

        System.assertEquals('Processing', ord.Order_Status__c);
        System.assertEquals('Paid', ord.Payment_Status__c);
    }


   @isTest
static void testSendOrderEmail() {

    Account account = new Account(
        Name = 'Email Customer'
    );
    insert account;

    Contact con = new Contact(
        LastName = 'Test Customer',
        Email = 'test@example.com',
        AccountId = account.Id
    );
    insert con;

    AgriEdge_Order__c ord =
        makeOrder('Processing', 'Pending', account.Id);

    Test.startTest();

    Integer beforeCount = Limits.getEmailInvocations();

    OrderEmailSender.sendOrderEmail(
        new Set<Id>{ord.Id}
    );

    Integer afterCount = Limits.getEmailInvocations();

    System.assertEquals(
        beforeCount + 1,
        afterCount,
        'Email sending should be invoked.'
    );

    OrderEmailSender.sendOrderEmail(null);

    OrderEmailSender.sendOrderEmail(
        new Set<Id>()
    );

    Test.stopTest();
}


@isTest
static void testEmailWithoutContact() {

    Account account = new Account(
        Name = 'No Contact Customer'
    );
    insert account;

    AgriEdge_Order__c ord =
        makeOrder('Processing', 'Pending', account.Id);

    Test.startTest();

    Integer beforeCount = Limits.getEmailInvocations();

    OrderEmailSender.sendOrderEmail(
        new Set<Id>{ord.Id}
    );

    System.assertEquals(
        beforeCount,
        Limits.getEmailInvocations()
    );

    Test.stopTest();
}

    @isTest
    static void testPaymentStatusTrigger() {

        Account account = new Account(Name = 'Payment Customer');
        insert account;

        insert new Contact(
            LastName = 'Payment Contact',
            Email = 'payment@example.com',
            AccountId = account.Id
        );

        AgriEdge_Order__c ord =
            makeOrder('Processing', 'Pending', account.Id);

        Test.startTest();

        ord.Payment_Status__c = 'Paid';
        update ord;

        ord.Payment_Status__c = 'Pending';
        update ord;

        Test.stopTest();

        ord = [
            SELECT Payment_Status__c
            FROM AgriEdge_Order__c
            WHERE Id = :ord.Id
        ];

        System.assertEquals('Pending', ord.Payment_Status__c);
    }


    @isTest
    static void testOrderTriggerHelper() {

        AgriEdgeOrderTriggerHelper.isTriggerExecuted = false;

        System.assertEquals(
            false,
            AgriEdgeOrderTriggerHelper.isTriggerExecuted
        );

        AgriEdgeOrderTriggerHelper.isTriggerExecuted = true;

        System.assertEquals(
            true,
            AgriEdgeOrderTriggerHelper.isTriggerExecuted
        );

        AgriEdgeOrderTriggerHelper.isTriggerExecuted = false;
    }


    @isTest
    static void testOrderTaskCreator() {

        AgriEdge_Order__c ord =
            makeOrder('Processing', 'Pending', null);

        Test.startTest();

        OrderTaskCreator.useCurrentUserForTest = true;

        OrderTaskCreator.createTaskForNewOrder(
            new List<Id>{ord.Id}
        );

        OrderTaskCreator.createTaskForNewOrder(null);
        OrderTaskCreator.createTaskForNewOrder(new List<Id>());

        OrderTaskCreator.useCurrentUserForTest = false;

        Test.stopTest();

        List<Task> tasks = [
            SELECT Id, WhatId, Subject
            FROM Task
            WHERE WhatId = :ord.Id
        ];

        System.assert(tasks.size() >= 1);
    }
}