public with sharing class OrderTaskCreator {

    @TestVisible
    private static Boolean useCurrentUserForTest = false;

    @InvocableMethod
    public static void createTaskForNewOrder(List<Id> orderIds) {

        if (orderIds == null || orderIds.isEmpty()) {
            return;
        }

        List<User> platformUsers;

        if (Test.isRunningTest() && useCurrentUserForTest) {

            platformUsers = [
                SELECT Id
                FROM User
                WHERE Id = :UserInfo.getUserId()
            ];

        } else {

            platformUsers = [
                SELECT Id
                FROM User
                WHERE Profile.Name = 'Platform 1'
                LIMIT 10
            ];
        }

        if (platformUsers.isEmpty()) {
            System.debug(
                'No users found with Platform 1 profile.'
            );
            return;
        }

        List<Task> tasks = new List<Task>();

        for (Id orderId : orderIds) {
            for (User usr : platformUsers) {

                tasks.add(new Task(
                    Subject = 'New Order Created',
                    Description =
                        'A new order has been created. Please create an Order Item record.',
                    WhatId = orderId,
                    OwnerId = usr.Id,
                    Status = 'Not Started',
                    Priority = 'High'
                ));
            }
        }

        if (!tasks.isEmpty()) {
            insert tasks;
        }
    }
}