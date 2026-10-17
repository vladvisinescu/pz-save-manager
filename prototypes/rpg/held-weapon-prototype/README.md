# Retired held-weapon prototype

AK-74 hand rendering now ships in the main mod through `PreviewEquipment.lua`, its registered hidden clothing asset and `PreviewMotion.lua`. This directory contains only a compatibility shim for users who previously enabled `PZSaveManagerHeldPrototype`. It requires the main mod and registers no duplicate assets, equipment locations or animation nodes. It can be disabled from the menu without losing preview features.

Mac testing proved the static AK-74 body can attach at `Bip01_Prop1` and use the native rifle idle loop alongside the outfit and backpack. The clothing XML requires `FileGuidTable.xml` registration. No Java changes or reflection are used. Magazine, bolt, aftermarket attachments and other gun types remain outside the current implementation.
