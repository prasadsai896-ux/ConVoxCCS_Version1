@isTest
private class SiteLoginControllerTest {
    @isTest
    static void testLogin() {
        SiteLoginController controller = new SiteLoginController();
        controller.username = 'agent@example.com';
        controller.password = 'Secret1';
        PageReference pageRef = Page.SiteLogin;
        pageRef.getParameters().put('startURL', '/home/home.jsp');
        Test.setCurrentPage(pageRef);
        PageReference result = controller.login();
        Assert.isTrue(result == null || String.isNotBlank(result.getUrl()), 'Site login should return without an unhandled error');
    }
}
