/**
 * Class containing tests for SiteRegisterController
 */
@IsTest public with sharing class SiteRegisterControllerTest {
    @IsTest(SeeAllData=true) static void testRegistration() {
        SiteRegisterController controller = new SiteRegisterController();
        controller.username = 'test@force.com';
        controller.email = 'test@force.com';
        controller.communityNickname = 'test';
        // registerUser will always return null when the page isn't accessed as a guest user
        System.assert(controller.registerUser() == null, 'registerUser should return null when not running as guest');
        
        controller.password = 'abcd1234';
        controller.confirmPassword = 'abcd123';
        System.assert(controller.registerUser() == null, 'registerUser should return null when passwords do not match');  
    }

    @IsTest(SeeAllData=true) static void testRegistrationSuccessBranchesWithOverrides() {
        SiteRegisterController controller = new SiteRegisterController();
        controller.username = 'success@force.com';
        controller.email = 'success@force.com';
        controller.communityNickname = 'successnick';

        SiteRegisterController.testPortalUserIdOverride = '005000000000001AAA';
        SiteRegisterController.testLoginPageOverride = new PageReference('/apex/testLoginTarget');
        controller.password = 'abcd1234';
        controller.confirmPassword = 'abcd1234';
        String loginUrl = controller.registerUser().getUrl();
        System.assert(
            loginUrl != null && loginUrl.toLowerCase().contains('testlogintarget'),
            'Expected redirect to login target page'
        );

        SiteRegisterController.testLoginPageOverride = null;
        controller.password = 'abcd1234';
        controller.confirmPassword = 'abcd1234';
        System.assertEquals(null, controller.registerUser(), 'Without login override in tests, Site.login path returns null');

        controller.password = null;
        controller.confirmPassword = null;
        String confirmUrl = controller.registerUser().getUrl();
        System.assert(
            confirmUrl != null && confirmUrl.toLowerCase().contains('siteregisterconfirm'),
            'Expected redirect to site register confirm page'
        );

        SiteRegisterController.testPortalUserIdOverride = null;
        controller.password = 'abcd1234';
        controller.confirmPassword = 'abcd1234';
        SiteRegisterController.testForcePortalUserNull = true;
        System.assertEquals(null, controller.registerUser(), 'When portal user is not created, controller should return null');
        SiteRegisterController.testForcePortalUserNull = false;
    }
}
