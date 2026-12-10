// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'shopping_list_item.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ShoppingListItem {

 String get id; String? get ingredientId; String? get defaultStorageMode; Map<String, int> get storageDays; bool get picked; String get name; double get quantity; MeasurementUnit get unit; String get category; bool get checked; bool get alreadyInPantry; List<String> get fromDishIds; bool get isGenerated; int? get estPriceVnd;
/// Create a copy of ShoppingListItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShoppingListItemCopyWith<ShoppingListItem> get copyWith => _$ShoppingListItemCopyWithImpl<ShoppingListItem>(this as ShoppingListItem, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ShoppingListItem&&(identical(other.id, id) || other.id == id)&&(identical(other.ingredientId, ingredientId) || other.ingredientId == ingredientId)&&(identical(other.defaultStorageMode, defaultStorageMode) || other.defaultStorageMode == defaultStorageMode)&&const DeepCollectionEquality().equals(other.storageDays, storageDays)&&(identical(other.picked, picked) || other.picked == picked)&&(identical(other.name, name) || other.name == name)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.unit, unit) || other.unit == unit)&&(identical(other.category, category) || other.category == category)&&(identical(other.checked, checked) || other.checked == checked)&&(identical(other.alreadyInPantry, alreadyInPantry) || other.alreadyInPantry == alreadyInPantry)&&const DeepCollectionEquality().equals(other.fromDishIds, fromDishIds)&&(identical(other.isGenerated, isGenerated) || other.isGenerated == isGenerated)&&(identical(other.estPriceVnd, estPriceVnd) || other.estPriceVnd == estPriceVnd));
}


@override
int get hashCode => Object.hash(runtimeType,id,ingredientId,defaultStorageMode,const DeepCollectionEquality().hash(storageDays),picked,name,quantity,unit,category,checked,alreadyInPantry,const DeepCollectionEquality().hash(fromDishIds),isGenerated,estPriceVnd);

@override
String toString() {
  return 'ShoppingListItem(id: $id, ingredientId: $ingredientId, defaultStorageMode: $defaultStorageMode, storageDays: $storageDays, picked: $picked, name: $name, quantity: $quantity, unit: $unit, category: $category, checked: $checked, alreadyInPantry: $alreadyInPantry, fromDishIds: $fromDishIds, isGenerated: $isGenerated, estPriceVnd: $estPriceVnd)';
}


}

/// @nodoc
abstract mixin class $ShoppingListItemCopyWith<$Res>  {
  factory $ShoppingListItemCopyWith(ShoppingListItem value, $Res Function(ShoppingListItem) _then) = _$ShoppingListItemCopyWithImpl;
@useResult
$Res call({
 String id, String? ingredientId, String? defaultStorageMode, Map<String, int> storageDays, bool picked, String name, double quantity, MeasurementUnit unit, String category, bool checked, bool alreadyInPantry, List<String> fromDishIds, bool isGenerated, int? estPriceVnd
});




}
/// @nodoc
class _$ShoppingListItemCopyWithImpl<$Res>
    implements $ShoppingListItemCopyWith<$Res> {
  _$ShoppingListItemCopyWithImpl(this._self, this._then);

  final ShoppingListItem _self;
  final $Res Function(ShoppingListItem) _then;

/// Create a copy of ShoppingListItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? ingredientId = freezed,Object? defaultStorageMode = freezed,Object? storageDays = null,Object? picked = null,Object? name = null,Object? quantity = null,Object? unit = null,Object? category = null,Object? checked = null,Object? alreadyInPantry = null,Object? fromDishIds = null,Object? isGenerated = null,Object? estPriceVnd = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,ingredientId: freezed == ingredientId ? _self.ingredientId : ingredientId // ignore: cast_nullable_to_non_nullable
as String?,defaultStorageMode: freezed == defaultStorageMode ? _self.defaultStorageMode : defaultStorageMode // ignore: cast_nullable_to_non_nullable
as String?,storageDays: null == storageDays ? _self.storageDays : storageDays // ignore: cast_nullable_to_non_nullable
as Map<String, int>,picked: null == picked ? _self.picked : picked // ignore: cast_nullable_to_non_nullable
as bool,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as double,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as MeasurementUnit,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,checked: null == checked ? _self.checked : checked // ignore: cast_nullable_to_non_nullable
as bool,alreadyInPantry: null == alreadyInPantry ? _self.alreadyInPantry : alreadyInPantry // ignore: cast_nullable_to_non_nullable
as bool,fromDishIds: null == fromDishIds ? _self.fromDishIds : fromDishIds // ignore: cast_nullable_to_non_nullable
as List<String>,isGenerated: null == isGenerated ? _self.isGenerated : isGenerated // ignore: cast_nullable_to_non_nullable
as bool,estPriceVnd: freezed == estPriceVnd ? _self.estPriceVnd : estPriceVnd // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [ShoppingListItem].
extension ShoppingListItemPatterns on ShoppingListItem {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ShoppingListItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ShoppingListItem() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ShoppingListItem value)  $default,){
final _that = this;
switch (_that) {
case _ShoppingListItem():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ShoppingListItem value)?  $default,){
final _that = this;
switch (_that) {
case _ShoppingListItem() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? ingredientId,  String? defaultStorageMode,  Map<String, int> storageDays,  bool picked,  String name,  double quantity,  MeasurementUnit unit,  String category,  bool checked,  bool alreadyInPantry,  List<String> fromDishIds,  bool isGenerated,  int? estPriceVnd)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ShoppingListItem() when $default != null:
return $default(_that.id,_that.ingredientId,_that.defaultStorageMode,_that.storageDays,_that.picked,_that.name,_that.quantity,_that.unit,_that.category,_that.checked,_that.alreadyInPantry,_that.fromDishIds,_that.isGenerated,_that.estPriceVnd);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? ingredientId,  String? defaultStorageMode,  Map<String, int> storageDays,  bool picked,  String name,  double quantity,  MeasurementUnit unit,  String category,  bool checked,  bool alreadyInPantry,  List<String> fromDishIds,  bool isGenerated,  int? estPriceVnd)  $default,) {final _that = this;
switch (_that) {
case _ShoppingListItem():
return $default(_that.id,_that.ingredientId,_that.defaultStorageMode,_that.storageDays,_that.picked,_that.name,_that.quantity,_that.unit,_that.category,_that.checked,_that.alreadyInPantry,_that.fromDishIds,_that.isGenerated,_that.estPriceVnd);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? ingredientId,  String? defaultStorageMode,  Map<String, int> storageDays,  bool picked,  String name,  double quantity,  MeasurementUnit unit,  String category,  bool checked,  bool alreadyInPantry,  List<String> fromDishIds,  bool isGenerated,  int? estPriceVnd)?  $default,) {final _that = this;
switch (_that) {
case _ShoppingListItem() when $default != null:
return $default(_that.id,_that.ingredientId,_that.defaultStorageMode,_that.storageDays,_that.picked,_that.name,_that.quantity,_that.unit,_that.category,_that.checked,_that.alreadyInPantry,_that.fromDishIds,_that.isGenerated,_that.estPriceVnd);case _:
  return null;

}
}

}

/// @nodoc


class _ShoppingListItem extends ShoppingListItem {
  const _ShoppingListItem({required this.id, this.ingredientId, this.defaultStorageMode, final  Map<String, int> storageDays = const <String, int>{}, this.picked = false, required this.name, required this.quantity, required this.unit, required this.category, this.checked = false, this.alreadyInPantry = false, final  List<String> fromDishIds = const <String>[], this.isGenerated = true, this.estPriceVnd}): _storageDays = storageDays,_fromDishIds = fromDishIds,super._();
  

@override final  String id;
@override final  String? ingredientId;
@override final  String? defaultStorageMode;
 final  Map<String, int> _storageDays;
@override@JsonKey() Map<String, int> get storageDays {
  if (_storageDays is EqualUnmodifiableMapView) return _storageDays;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_storageDays);
}

@override@JsonKey() final  bool picked;
@override final  String name;
@override final  double quantity;
@override final  MeasurementUnit unit;
@override final  String category;
@override@JsonKey() final  bool checked;
@override@JsonKey() final  bool alreadyInPantry;
 final  List<String> _fromDishIds;
@override@JsonKey() List<String> get fromDishIds {
  if (_fromDishIds is EqualUnmodifiableListView) return _fromDishIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fromDishIds);
}

@override@JsonKey() final  bool isGenerated;
@override final  int? estPriceVnd;

/// Create a copy of ShoppingListItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShoppingListItemCopyWith<_ShoppingListItem> get copyWith => __$ShoppingListItemCopyWithImpl<_ShoppingListItem>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ShoppingListItem&&(identical(other.id, id) || other.id == id)&&(identical(other.ingredientId, ingredientId) || other.ingredientId == ingredientId)&&(identical(other.defaultStorageMode, defaultStorageMode) || other.defaultStorageMode == defaultStorageMode)&&const DeepCollectionEquality().equals(other._storageDays, _storageDays)&&(identical(other.picked, picked) || other.picked == picked)&&(identical(other.name, name) || other.name == name)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.unit, unit) || other.unit == unit)&&(identical(other.category, category) || other.category == category)&&(identical(other.checked, checked) || other.checked == checked)&&(identical(other.alreadyInPantry, alreadyInPantry) || other.alreadyInPantry == alreadyInPantry)&&const DeepCollectionEquality().equals(other._fromDishIds, _fromDishIds)&&(identical(other.isGenerated, isGenerated) || other.isGenerated == isGenerated)&&(identical(other.estPriceVnd, estPriceVnd) || other.estPriceVnd == estPriceVnd));
}


@override
int get hashCode => Object.hash(runtimeType,id,ingredientId,defaultStorageMode,const DeepCollectionEquality().hash(_storageDays),picked,name,quantity,unit,category,checked,alreadyInPantry,const DeepCollectionEquality().hash(_fromDishIds),isGenerated,estPriceVnd);

@override
String toString() {
  return 'ShoppingListItem(id: $id, ingredientId: $ingredientId, defaultStorageMode: $defaultStorageMode, storageDays: $storageDays, picked: $picked, name: $name, quantity: $quantity, unit: $unit, category: $category, checked: $checked, alreadyInPantry: $alreadyInPantry, fromDishIds: $fromDishIds, isGenerated: $isGenerated, estPriceVnd: $estPriceVnd)';
}


}

/// @nodoc
abstract mixin class _$ShoppingListItemCopyWith<$Res> implements $ShoppingListItemCopyWith<$Res> {
  factory _$ShoppingListItemCopyWith(_ShoppingListItem value, $Res Function(_ShoppingListItem) _then) = __$ShoppingListItemCopyWithImpl;
@override @useResult
$Res call({
 String id, String? ingredientId, String? defaultStorageMode, Map<String, int> storageDays, bool picked, String name, double quantity, MeasurementUnit unit, String category, bool checked, bool alreadyInPantry, List<String> fromDishIds, bool isGenerated, int? estPriceVnd
});




}
/// @nodoc
class __$ShoppingListItemCopyWithImpl<$Res>
    implements _$ShoppingListItemCopyWith<$Res> {
  __$ShoppingListItemCopyWithImpl(this._self, this._then);

  final _ShoppingListItem _self;
  final $Res Function(_ShoppingListItem) _then;

/// Create a copy of ShoppingListItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? ingredientId = freezed,Object? defaultStorageMode = freezed,Object? storageDays = null,Object? picked = null,Object? name = null,Object? quantity = null,Object? unit = null,Object? category = null,Object? checked = null,Object? alreadyInPantry = null,Object? fromDishIds = null,Object? isGenerated = null,Object? estPriceVnd = freezed,}) {
  return _then(_ShoppingListItem(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,ingredientId: freezed == ingredientId ? _self.ingredientId : ingredientId // ignore: cast_nullable_to_non_nullable
as String?,defaultStorageMode: freezed == defaultStorageMode ? _self.defaultStorageMode : defaultStorageMode // ignore: cast_nullable_to_non_nullable
as String?,storageDays: null == storageDays ? _self._storageDays : storageDays // ignore: cast_nullable_to_non_nullable
as Map<String, int>,picked: null == picked ? _self.picked : picked // ignore: cast_nullable_to_non_nullable
as bool,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as double,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as MeasurementUnit,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,checked: null == checked ? _self.checked : checked // ignore: cast_nullable_to_non_nullable
as bool,alreadyInPantry: null == alreadyInPantry ? _self.alreadyInPantry : alreadyInPantry // ignore: cast_nullable_to_non_nullable
as bool,fromDishIds: null == fromDishIds ? _self._fromDishIds : fromDishIds // ignore: cast_nullable_to_non_nullable
as List<String>,isGenerated: null == isGenerated ? _self.isGenerated : isGenerated // ignore: cast_nullable_to_non_nullable
as bool,estPriceVnd: freezed == estPriceVnd ? _self.estPriceVnd : estPriceVnd // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

// dart format on
