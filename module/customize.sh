ui_print "- Installing Pixel 6 BT500 (RTL8761BU) + AC56 (RTL8812AU) drivers"
ui_print "- Target kernel: 6.1.162-android14-11-g9dd05ae3a1de-ab16261587"
set_perm_recursive "$MODPATH/drivers" 0 0 0755 0644
set_perm_recursive "$MODPATH/system/vendor/firmware/rtl_bt" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
