using System;
using System.Web;
using System.Web.UI;
using Webebook.Security;

namespace Webebook.WebForm.Admin
{
    public partial class NhapTruyen : Page
    {
        protected override void OnInit(EventArgs e)
        {
            int user;
            if (!int.TryParse(Convert.ToString(Session["UserID"]), out user)
                || !ReadingAccess.IsActiveAdmin(user))
            {
                throw new HttpException(403, "Bạn không có quyền quản trị.");
            }

            ViewStateUserKey = Session.SessionID;
            if (Session["ImportCSRF"] == null)
            {
                Session["ImportCSRF"] = Guid.NewGuid().ToString("N");
            }

            ReadingAccess.NoStore(Response);
            base.OnInit(e);
        }
    }
}
