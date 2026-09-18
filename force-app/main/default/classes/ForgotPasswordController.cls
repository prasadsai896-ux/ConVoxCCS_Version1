/**
 * An apex page controller that exposes the site forgot password functionality
 */
public with sharing class ForgotPasswordController {
    public String username {get; set;}   
    @TestVisible private static Boolean testForgotPasswordSuccessOverride;
       
    public ForgotPasswordController() {}
	
  	public PageReference forgotPassword() {
  		Boolean overrideSuccess = Test.isRunningTest() ? testForgotPasswordSuccessOverride : null;
  		boolean success = overrideSuccess == null ? Site.forgotPassword(username) : overrideSuccess;
  		PageReference pr = Page.ForgotPasswordConfirm;
  		pr.setRedirect(true);
  		
  		if (success) {  			
  			return pr;
  		}
  		return null;
  	}
}
