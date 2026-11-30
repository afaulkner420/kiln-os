################################################################################
#
# ad5m-recovery
#
################################################################################

AD5M_RECOVERY_VERSION = 1
AD5M_RECOVERY_SITE = $(BR2_EXTERNAL_AD5X_PATH)/package/ad5m-recovery
AD5M_RECOVERY_SITE_METHOD = local
AD5M_RECOVERY_LICENSE = GPL-3.0
# Shared with the main OS: slot helpers, network, watchdog feeder,
# root's password kept on /data (ad5m-passwd, lib/rootpw.sh).
AD5M_RECOVERY_MAIN = $(BR2_EXTERNAL_AD5X_PATH)/package/ad5m-system
AD5M_RECOVERY_DEPENDENCIES = mbedtls ad5x-system

define AD5M_RECOVERY_BUILD_CMDS
	$(TARGET_CC) $(TARGET_CFLAGS) -Wall -O2 -o $(@D)/ad5m-ff-decrypt \
		$(@D)/src/ad5m-ff-decrypt.c $(TARGET_LDFLAGS) -lmbedcrypto
endef

define AD5M_RECOVERY_INSTALL_TARGET_CMDS
	$(INSTALL) -D -m 0755 $(@D)/ad5m-ff-decrypt $(TARGET_DIR)/usr/bin/ad5m-ff-decrypt
	$(INSTALL) -D -m 0644 $(@D)/lib/recovery.sh \
		$(TARGET_DIR)/usr/lib/ad5m-recovery/recovery.sh
	$(INSTALL) -D -m 0755 $(@D)/lib/swu-postupdate \
		$(TARGET_DIR)/usr/lib/ad5m-recovery/swu-postupdate
	$(INSTALL) -D -m 0755 $(@D)/swupdate/mk-sw-description.sh \
		$(TARGET_DIR)/usr/lib/ad5m-recovery/mk-sw-description.sh
	$(INSTALL) -D -m 0755 $(@D)/swupdate/ad5m-slot-b.sh \
		$(TARGET_DIR)/usr/lib/ad5m-recovery/ad5m-slot-b.sh
	for f in $(@D)/bin/*; do \
		$(INSTALL) -D -m 0755 $$f $(TARGET_DIR)/usr/bin/$$(basename $$f) \
			|| exit 1; \
	done
	for f in $(@D)/init.d/S*; do \
		$(INSTALL) -D -m 0755 $$f $(TARGET_DIR)/etc/init.d/$$(basename $$f) \
			|| exit 1; \
	done
	$(AD5X_SYSTEM_INSTALL_VENDOR_SUPPORT)
	$(AD5X_SYSTEM_INSTALL_ROOT_PASSWORD)
	for s in S05ad5m-watchdog S06ad5m-modules S41ad5m-eth S42ad5m-wifi; do \
		$(INSTALL) -D -m 0755 $(AD5M_RECOVERY_MAIN)/init.d/$$s \
			$(TARGET_DIR)/etc/init.d/$$s || exit 1; \
	done
endef

$(eval $(generic-package))
