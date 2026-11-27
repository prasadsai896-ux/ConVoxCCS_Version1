/**
 * An apex page controller that exposes the site forgot password functionality
 */
@IsTest public with sharing class ForgotPasswordControllerTest {
  	 @IsTest(SeeAllData=true) public static void testForgotPasswordController() {
    	// Instantiate a new controller with all parameters in the page
    	ForgotPasswordController controller = new ForgotPasswordController();
    	controller.username = 'test@salesforce.com';     	
    
    	System.assertEquals(controller.forgotPassword(),null); 
    }

    @IsTest(SeeAllData=true) public static void testForgotPasswordSuccessBranch() {
        ForgotPasswordController controller = new ForgotPasswordController();
        controller.username = 'test@salesforce.com';
        ForgotPasswordController.testForgotPasswordSuccessOverride = true;
        PageReference pr = controller.forgotPassword();
        System.assertNotEquals(null, pr);
        System.assert(pr.getUrl().toLowerCase().contains('forgotpasswordconfirm'), 'Expected forgot-password confirmation page');
        ForgotPasswordController.testForgotPasswordSuccessOverride = null;
    }
}