// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'user.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$User {

 String get id; String get phone; String? get name; String? get email; DietaryPreference? get dietaryPreference; NutritionProfile get nutritionProfile; Map<String, dynamic> get rawPreferences; String? get avatarUrl;
/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserCopyWith<User> get copyWith => _$UserCopyWithImpl<User>(this as User, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is User&&(identical(other.id, id) || other.id == id)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.name, name) || other.name == name)&&(identical(other.email, email) || other.email == email)&&(identical(other.dietaryPreference, dietaryPreference) || other.dietaryPreference == dietaryPreference)&&(identical(other.nutritionProfile, nutritionProfile) || other.nutritionProfile == nutritionProfile)&&const DeepCollectionEquality().equals(other.rawPreferences, rawPreferences)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}


@override
int get hashCode => Object.hash(runtimeType,id,phone,name,email,dietaryPreference,nutritionProfile,const DeepCollectionEquality().hash(rawPreferences),avatarUrl);

@override
String toString() {
  return 'User(id: $id, phone: $phone, name: $name, email: $email, dietaryPreference: $dietaryPreference, nutritionProfile: $nutritionProfile, rawPreferences: $rawPreferences, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class $UserCopyWith<$Res>  {
  factory $UserCopyWith(User value, $Res Function(User) _then) = _$UserCopyWithImpl;
@useResult
$Res call({
 String id, String phone, String? name, String? email, DietaryPreference? dietaryPreference, NutritionProfile nutritionProfile, Map<String, dynamic> rawPreferences, String? avatarUrl
});


$NutritionProfileCopyWith<$Res> get nutritionProfile;

}
/// @nodoc
class _$UserCopyWithImpl<$Res>
    implements $UserCopyWith<$Res> {
  _$UserCopyWithImpl(this._self, this._then);

  final User _self;
  final $Res Function(User) _then;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? phone = null,Object? name = freezed,Object? email = freezed,Object? dietaryPreference = freezed,Object? nutritionProfile = null,Object? rawPreferences = null,Object? avatarUrl = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,phone: null == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,dietaryPreference: freezed == dietaryPreference ? _self.dietaryPreference : dietaryPreference // ignore: cast_nullable_to_non_nullable
as DietaryPreference?,nutritionProfile: null == nutritionProfile ? _self.nutritionProfile : nutritionProfile // ignore: cast_nullable_to_non_nullable
as NutritionProfile,rawPreferences: null == rawPreferences ? _self.rawPreferences : rawPreferences // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,avatarUrl: freezed == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$NutritionProfileCopyWith<$Res> get nutritionProfile {
  
  return $NutritionProfileCopyWith<$Res>(_self.nutritionProfile, (value) {
    return _then(_self.copyWith(nutritionProfile: value));
  });
}
}


/// Adds pattern-matching-related methods to [User].
extension UserPatterns on User {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _User value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _User() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _User value)  $default,){
final _that = this;
switch (_that) {
case _User():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _User value)?  $default,){
final _that = this;
switch (_that) {
case _User() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String phone,  String? name,  String? email,  DietaryPreference? dietaryPreference,  NutritionProfile nutritionProfile,  Map<String, dynamic> rawPreferences,  String? avatarUrl)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that.id,_that.phone,_that.name,_that.email,_that.dietaryPreference,_that.nutritionProfile,_that.rawPreferences,_that.avatarUrl);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String phone,  String? name,  String? email,  DietaryPreference? dietaryPreference,  NutritionProfile nutritionProfile,  Map<String, dynamic> rawPreferences,  String? avatarUrl)  $default,) {final _that = this;
switch (_that) {
case _User():
return $default(_that.id,_that.phone,_that.name,_that.email,_that.dietaryPreference,_that.nutritionProfile,_that.rawPreferences,_that.avatarUrl);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String phone,  String? name,  String? email,  DietaryPreference? dietaryPreference,  NutritionProfile nutritionProfile,  Map<String, dynamic> rawPreferences,  String? avatarUrl)?  $default,) {final _that = this;
switch (_that) {
case _User() when $default != null:
return $default(_that.id,_that.phone,_that.name,_that.email,_that.dietaryPreference,_that.nutritionProfile,_that.rawPreferences,_that.avatarUrl);case _:
  return null;

}
}

}

/// @nodoc


class _User extends User {
  const _User({required this.id, required this.phone, this.name, this.email, this.dietaryPreference, this.nutritionProfile = const NutritionProfile(), final  Map<String, dynamic> rawPreferences = const <String, dynamic>{}, this.avatarUrl}): _rawPreferences = rawPreferences,super._();
  

@override final  String id;
@override final  String phone;
@override final  String? name;
@override final  String? email;
@override final  DietaryPreference? dietaryPreference;
@override@JsonKey() final  NutritionProfile nutritionProfile;
 final  Map<String, dynamic> _rawPreferences;
@override@JsonKey() Map<String, dynamic> get rawPreferences {
  if (_rawPreferences is EqualUnmodifiableMapView) return _rawPreferences;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_rawPreferences);
}

@override final  String? avatarUrl;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserCopyWith<_User> get copyWith => __$UserCopyWithImpl<_User>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _User&&(identical(other.id, id) || other.id == id)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.name, name) || other.name == name)&&(identical(other.email, email) || other.email == email)&&(identical(other.dietaryPreference, dietaryPreference) || other.dietaryPreference == dietaryPreference)&&(identical(other.nutritionProfile, nutritionProfile) || other.nutritionProfile == nutritionProfile)&&const DeepCollectionEquality().equals(other._rawPreferences, _rawPreferences)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}


@override
int get hashCode => Object.hash(runtimeType,id,phone,name,email,dietaryPreference,nutritionProfile,const DeepCollectionEquality().hash(_rawPreferences),avatarUrl);

@override
String toString() {
  return 'User(id: $id, phone: $phone, name: $name, email: $email, dietaryPreference: $dietaryPreference, nutritionProfile: $nutritionProfile, rawPreferences: $rawPreferences, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class _$UserCopyWith<$Res> implements $UserCopyWith<$Res> {
  factory _$UserCopyWith(_User value, $Res Function(_User) _then) = __$UserCopyWithImpl;
@override @useResult
$Res call({
 String id, String phone, String? name, String? email, DietaryPreference? dietaryPreference, NutritionProfile nutritionProfile, Map<String, dynamic> rawPreferences, String? avatarUrl
});


@override $NutritionProfileCopyWith<$Res> get nutritionProfile;

}
/// @nodoc
class __$UserCopyWithImpl<$Res>
    implements _$UserCopyWith<$Res> {
  __$UserCopyWithImpl(this._self, this._then);

  final _User _self;
  final $Res Function(_User) _then;

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? phone = null,Object? name = freezed,Object? email = freezed,Object? dietaryPreference = freezed,Object? nutritionProfile = null,Object? rawPreferences = null,Object? avatarUrl = freezed,}) {
  return _then(_User(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,phone: null == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,dietaryPreference: freezed == dietaryPreference ? _self.dietaryPreference : dietaryPreference // ignore: cast_nullable_to_non_nullable
as DietaryPreference?,nutritionProfile: null == nutritionProfile ? _self.nutritionProfile : nutritionProfile // ignore: cast_nullable_to_non_nullable
as NutritionProfile,rawPreferences: null == rawPreferences ? _self._rawPreferences : rawPreferences // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,avatarUrl: freezed == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of User
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$NutritionProfileCopyWith<$Res> get nutritionProfile {
  
  return $NutritionProfileCopyWith<$Res>(_self.nutritionProfile, (value) {
    return _then(_self.copyWith(nutritionProfile: value));
  });
}
}

// dart format on
