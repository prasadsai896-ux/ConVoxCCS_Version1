/**
 * An apex page controller that exposes the site login functionality
 */
@IsTest public with sharing class SiteLoginControllerTest {
    @IsTest(SeeAllData=true) public static void testSiteLoginController() {
        // Instantiate a new controller with all parameters in the page
        SiteLoginController controller = new SiteLoginController();
        controller.username = 'test@salesforce.com';
        controller.password = '123456';

        System.assertEquals(controller.login(), null);
    }

    @IsTest(SeeAllData=true) public static void testSiteLoginWithStartUrl() {
        PageReference page = new PageReference('/');
        page.getParameters().put('startURL', '/home/home.jsp');
        Test.setCurrentPage(page);

        SiteLoginController controller = new SiteLoginController();
        controller.username = 'test@salesforce.com';
        controller.password = '123456';

        System.assertEquals(controller.login(), null);
    }
}