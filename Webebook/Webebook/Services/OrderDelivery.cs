using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace Webebook.Services
{
    [Serializable]
    public sealed class DeliveryInfo
    {
        public string RecipientName { get; set; }
        public string Phone { get; set; }
        public string Address { get; set; }
        public string Note { get; set; }
        public bool SaveAsDefault { get; set; }
    }

    public static class OrderDeliveryHelper
    {
        public const string StatusPending = "Pending";
        public const string StatusPacking = "Packing";
        public const string StatusShipping = "Shipping";
        public const string StatusDelivered = "Delivered";
        public const string StatusCancelled = "Cancelled";

        public static readonly string[] ValidStatuses =
        {
            StatusPending,
            StatusPacking,
            StatusShipping,
            StatusDelivered,
            StatusCancelled
        };

        public static readonly string[] AvailableCarriers =
        {
            "Giao Hàng Nhanh (GHN)",
            "Giao Hàng Tiết Kiệm (GHTK)",
            "Viettel Post",
            "VNPost",
            "Tự giao nội bộ"
        };

        public static string NormalizeStatus(string status)
        {
            if (string.IsNullOrWhiteSpace(status)) return StatusPending;
            switch (status.Trim().ToLowerInvariant())
            {
                case "pending":
                case "chờ xử lý":
                case "chờ giao":
                    return StatusPending;
                case "packing":
                case "processing":
                case "đang đóng gói":
                    return StatusPacking;
                case "shipping":
                case "shipped":
                case "đang giao":
                case "đang giao hàng":
                    return StatusShipping;
                case "delivered":
                case "đã giao":
                    return StatusDelivered;
                case "cancelled":
                case "canceled":
                case "đã hủy":
                    return StatusCancelled;
                default:
                    return StatusPending;
            }
        }

        public static bool IsValidStatus(string status)
        {
            return ValidStatuses.Contains(status, StringComparer.OrdinalIgnoreCase);
        }

        public static DeliveryInfo ValidateAndNormalize(DeliveryInfo input)
        {
            if (input == null)
                throw new InvalidOperationException("Vui lòng nhập đầy đủ thông tin nhận sách.");

            string name = (input.RecipientName ?? string.Empty).Trim();
            string phone = (input.Phone ?? string.Empty).Trim();
            string address = (input.Address ?? string.Empty).Trim();
            string note = (input.Note ?? string.Empty).Trim();

            if (name.Length < 2 || name.Length > 100)
                throw new InvalidOperationException("Họ tên người nhận sách phải từ 2 đến 100 ký tự.");

            string digitsOnly = Regex.Replace(phone, @"[^\d]", string.Empty);
            if (phone.Length > 20 || digitsOnly.Length < 8 || digitsOnly.Length > 15 || !Regex.IsMatch(phone, @"^[0-9+\-\.\s()]+$"))
                throw new InvalidOperationException("Số điện thoại nhận hàng không hợp lệ (cần 8-15 chữ số).");

            if (address.Length < 5 || address.Length > 500)
                throw new InvalidOperationException("Địa chỉ giao sách phải từ 5 đến 500 ký tự.");

            if (note.Length > 500)
                throw new InvalidOperationException("Ghi chú giao hàng tối đa 500 ký tự.");

            return new DeliveryInfo
            {
                RecipientName = name,
                Phone = phone,
                Address = address,
                Note = string.IsNullOrEmpty(note) ? null : note,
                SaveAsDefault = input.SaveAsDefault
            };
        }

        public static string GetStatusText(string status)
        {
            switch (NormalizeStatus(status))
            {
                case StatusPending:
                    return "Chờ chuẩn bị sách";
                case StatusPacking:
                    return "Đang đóng gói";
                case StatusShipping:
                    return "Đang giao sách";
                case StatusDelivered:
                    return "Đã giao sách";
                case StatusCancelled:
                    return "Đã hủy giao";
                default:
                    return "Chờ chuẩn bị sách";
            }
        }

        public static string GetBadgeCssClass(string status)
        {
            const string baseClass = "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold border";
            switch (NormalizeStatus(status))
            {
                case StatusPending:
                    return baseClass + " bg-amber-50 text-amber-800 border-amber-200";
                case StatusPacking:
                    return baseClass + " bg-sky-50 text-sky-800 border-sky-200";
                case StatusShipping:
                    return baseClass + " bg-indigo-50 text-indigo-800 border-indigo-200";
                case StatusDelivered:
                    return baseClass + " bg-emerald-50 text-emerald-800 border-emerald-200";
                case StatusCancelled:
                    return baseClass + " bg-rose-50 text-rose-800 border-rose-200";
                default:
                    return baseClass + " bg-gray-100 text-gray-800 border-gray-200";
            }
        }

        public static string GetStatusIconClass(string status)
        {
            switch (NormalizeStatus(status))
            {
                case StatusPending:
                    return "fas fa-clock";
                case StatusPacking:
                    return "fas fa-box-open";
                case StatusShipping:
                    return "fas fa-shipping-fast";
                case StatusDelivered:
                    return "fas fa-check-double";
                case StatusCancelled:
                    return "fas fa-ban";
                default:
                    return "fas fa-truck";
            }
        }

        public static int GetStepIndex(string status)
        {
            switch (NormalizeStatus(status))
            {
                case StatusPending:
                    return 0;
                case StatusPacking:
                    return 1;
                case StatusShipping:
                    return 2;
                case StatusDelivered:
                    return 3;
                case StatusCancelled:
                    return -1;
                default:
                    return 0;
            }
        }
    }
}
