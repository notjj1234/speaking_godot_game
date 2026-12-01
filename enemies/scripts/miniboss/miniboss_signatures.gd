class_name MinibossSignatures
extends RefCounted

## Builds the signature node named by a HordeCurve.MINIBOSSES "signature" id
## (null for none / unknown). Kept apart from MinibossSignature so the base
## class never references its own subclasses.
static func make(id: StringName) -> MinibossSignature:
	match id:
		&"hop_slam":
			return SignatureHopSlam.new()
		&"boomerang":
			return SignatureBoomerang.new()
		&"double_charge":
			return SignatureDoubleCharge.new()
		&"frost_trail":
			return SignatureFrostTrail.new()
	return null
