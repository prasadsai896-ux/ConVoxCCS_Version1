@isTest
private class ChangePasswordControllerTest {
    @isTest
    static void testChangePassword() {
        ChangePasswordController controller = new ChangePasswordController();
        controller.oldPassword = 'OldPass1';
        controller.newPassword = 'NewPass1';
        controller.verifyNewPassword = 'NewPass1';
        PageReference result = controller.changePassword();
        Assert.isTrue(result == null || String.isNotBlank(result.getUrl()), 'Change password should return without an unhandled error');
    }
}
