using System;
namespace Webebook.Services {
 public static class LibraryOffers {
  public static bool Active { get { return TimeZoneInfo.ConvertTimeBySystemTimeZoneId(DateTime.UtcNow,"SE Asia Standard Time").Date <= new DateTime(2026,12,31); } }
  public static decimal Discount(decimal total,string code) {
   if(string.IsNullOrWhiteSpace(code))return 0;
   if(!Active || !string.Equals(code.Trim(),"EB10",StringComparison.OrdinalIgnoreCase))throw new InvalidOperationException("Mã ưu đãi không hợp lệ hoặc đã hết hạn.");
   return Math.Min(50000m,Math.Round(total*0.10m,0,MidpointRounding.AwayFromZero));
  }
 }
}
