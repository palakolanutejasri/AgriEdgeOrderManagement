public class OrderEmailSender {

    public static void sendOrderEmail(Set<Id> orderIds) {

        if (orderIds == null || orderIds.isEmpty()) {
            return;
        }

        // Fetch Order Details
        List<AgriEdge_Order__c> orders = [
            SELECT Id, Name, Total_Amount__c,
                   Payment_Status__c, Order_Status__c,
                   Customer__c, CreatedDate,
                   Shipping_Address__c,
                   Discounted_Total__c
            FROM AgriEdge_Order__c
            WHERE Id IN :orderIds
        ];

        if (orders.isEmpty()) {
            return;
        }

        // Collect Customer Accounts
        Set<Id> accountIds = new Set<Id>();

        for (AgriEdge_Order__c ord : orders) {
            if (ord.Customer__c != null) {
                accountIds.add(ord.Customer__c);
            }
        }

        if (accountIds.isEmpty()) {
            return;
        }

        // Fetch Contact Email Addresses
        Map<Id, List<String>> accountEmails =
            new Map<Id, List<String>>();

        for (Contact con : [
            SELECT Id, Email, AccountId
            FROM Contact
            WHERE AccountId IN :accountIds
            AND Email != null
        ]) {

            if (!accountEmails.containsKey(con.AccountId)) {
                accountEmails.put(
                    con.AccountId,
                    new List<String>()
                );
            }

            accountEmails.get(con.AccountId).add(con.Email);
        }

        // Prepare Email Messages
        List<Messaging.SingleEmailMessage> emails =
            new List<Messaging.SingleEmailMessage>();

        for (AgriEdge_Order__c ord : orders) {

            if (
                ord.Customer__c == null ||
                !accountEmails.containsKey(ord.Customer__c)
            ) {
                continue;
            }

            String emailBody =
                'Dear Customer,<br/><br/>' +
                'Your order has been updated successfully.<br/><br/>' +

                '<b>Order Details</b><br/><br/>' +

                '<b>Order Name:</b> ' +
                ord.Name + '<br/>' +

                '<b>Order Status:</b> ' +
                ord.Order_Status__c + '<br/>' +

                '<b>Total Amount:</b> ' +
                String.valueOf(ord.Total_Amount__c) + '<br/>' +

                '<b>Payment Status:</b> ' +
                ord.Payment_Status__c + '<br/>' +

                '<b>Shipping Address:</b> ' +
                ord.Shipping_Address__c + '<br/>' +

                '<b>Created Date:</b> ' +
                ord.CreatedDate.format() + '<br/><br/>' +

                '<b>Total Amount Paid (Including Discount):</b> ' +
                String.valueOf(ord.Discounted_Total__c) +
                '<br/><br/>' +

                'Thank you for your business!<br/><br/>' +
                'Best Regards,<br/>' +
                'AgriEdge Team';

            Messaging.SingleEmailMessage email =
                new Messaging.SingleEmailMessage();

            email.setToAddresses(
                accountEmails.get(ord.Customer__c)
            );

            email.setSubject(
                'AgriEdge - Your Order Status Update'
            );

            email.setHtmlBody(emailBody);

            email.setSaveAsActivity(false);

            emails.add(email);
        }

        // Send Emails
        if (!emails.isEmpty()) {

            Messaging.SendEmailResult[] results =
                Messaging.sendEmail(emails, false);

            for (Integer i = 0; i < results.size(); i++) {

                if (results[i].isSuccess()) {

                    System.debug(
                        'Order email sent successfully.'
                    );

                } else {

                    for (
                        Messaging.SendEmailError err :
                        results[i].getErrors()
                    ) {

                        System.debug(
                            'Email sending failed: ' +
                            err.getMessage()
                        );
                    }
                }
            }
        }
    }
}