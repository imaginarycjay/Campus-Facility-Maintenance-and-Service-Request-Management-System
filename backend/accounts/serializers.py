from django.contrib.auth import authenticate, get_user_model
from django.contrib.auth.password_validation import validate_password
from rest_framework import serializers

User = get_user_model()


class UserSerializer(serializers.ModelSerializer):
    full_name = serializers.CharField(read_only=True)
    role_display = serializers.CharField(source="get_role_display", read_only=True)

    class Meta:
        model = User
        fields = [
            "id",
            "username",
            "email",
            "first_name",
            "last_name",
            "full_name",
            "role",
            "role_display",
            "department",
            "phone_number",
            "avatar",
            "is_active",
        ]
        read_only_fields = ["id", "username", "role", "role_display", "is_active"]


MAX_AVATAR_SIZE_BYTES = 5 * 1024 * 1024


class ProfileUpdateSerializer(serializers.ModelSerializer):
    """Allows authenticated users to update basic profile info and avatar (never their role)."""

    class Meta:
        model = User
        fields = ["email", "first_name", "last_name", "department", "phone_number", "avatar"]

    def validate_avatar(self, value):
        if value and value.size > MAX_AVATAR_SIZE_BYTES:
            raise serializers.ValidationError("Profile picture must not exceed 5 MB.")
        return value


class LoginSerializer(serializers.Serializer):
    username = serializers.CharField()
    password = serializers.CharField(write_only=True, trim_whitespace=False)

    def validate(self, attrs):
        username = attrs.get("username")
        password = attrs.get("password")
        user = authenticate(
            request=self.context.get("request"),
            username=username,
            password=password,
        )
        if not user:
            raise serializers.ValidationError("Invalid username or password.")
        if not user.is_active:
            raise serializers.ValidationError("This user account is inactive.")
        attrs["user"] = user
        return attrs


class AuthTokenResponseSerializer(serializers.Serializer):
    token = serializers.CharField()
    user = UserSerializer()


class RegisterSerializer(serializers.ModelSerializer):
    """
    Public registration endpoint for campus requesters (students/faculty/staff).
    Always assigns role=REQUESTER server-side to prevent privilege escalation.
    """

    password = serializers.CharField(write_only=True, min_length=8)

    class Meta:
        model = User
        fields = [
            "username",
            "password",
            "email",
            "first_name",
            "last_name",
            "department",
            "phone_number",
        ]

    def validate_password(self, value):
        validate_password(value)
        return value

    def create(self, validated_data):
        password = validated_data.pop("password")
        user = User(**validated_data)
        user.role = User.Role.REQUESTER
        user.set_password(password)
        user.save()
        return user
