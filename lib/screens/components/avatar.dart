import 'package:flutter/material.dart';
import 'package:jmcomic3/screens/components/images.dart';

const double _avatarMargin = 5;

// 头像
class Avatar extends StatelessWidget {
  final String photoName;
  final double size;

  const Avatar(this.photoName, {this.size = 50, Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(_avatarMargin),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.all(Radius.circular(size)),
        child: photoName == "?v=0?v="
            ? Icon(
                Icons.query_builder_sharp,
                color: Theme.of(context).brightness == Brightness.light
                    ? Colors.black54
                    : Colors.white,
                size: size,
              )
            : JMPhotoImage(
                photoName: photoName,
                width: size,
                height: size,
              ),
      ),
    );
  }
}
